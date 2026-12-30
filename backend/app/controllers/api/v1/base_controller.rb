module Api
  module V1
    class BaseController < ActionController::API
      include ActionController::HttpAuthentication::Token::ControllerMethods

      # Bodies must name their resource explicitly.
      wrap_parameters false

      MAX_PER_PAGE = 100

      before_action :authenticate
      before_action :set_event_context

      # A person's work in the studio is not held up by the applications that act for them.
      rate_limit to: 600, within: 1.minute, by: -> { current_token.id }, scope: "api_key", if: -> { current_token&.key? }, with: -> {
        render_error("rate_limited", "This API key sent too many requests. Try again in a minute.", :too_many_requests)
      }

      # Declared from general to specific: Rails checks the last one first.
      rescue_from ActiveRecord::RecordNotFound do
        render_error("not_found", "The resource does not exist.", :not_found)
      end
      rescue_from ActiveRecord::RecordInvalid do |error|
        render_error("validation_failed", error.record.errors.full_messages.to_sentence, :unprocessable_content,
                     details: error.record.errors.to_hash)
      end
      rescue_from ActionController::ParameterMissing do |error|
        render_error("invalid_request", error.message.lines.first.strip, :bad_request)
      end
      rescue_from ActionDispatch::Http::Parameters::ParseError do
        render_error("invalid_request", "The request body is not valid JSON.", :bad_request)
      end
      rescue_from DomainError do |error|
        render_error(error.code, error.message, error.status)
      end

      private

      attr_reader :current_token

      def current_user = current_token&.user

      def authenticate
        @current_token = authenticate_with_http_token { |plaintext, _| ApiToken.authenticate(plaintext) }
        return current_token.used! if current_token

        response.set_header("WWW-Authenticate", "Bearer")
        render_error("unauthorized", "Provide a valid API token.", :unauthorized)
      end

      def set_event_context
        Rails.event.set_context(correlation_id: request.request_id, user_id: current_user&.id,
                                api_key_id: (current_token.id if current_token&.key?))
      end

      # Whose requests count together towards a rate limit.
      def rate_limit_owner = current_token.key? ? current_token.id : current_user.id

      # Every lookup starts here. Records in other workspaces look the same as missing ones.
      def workspace_ids = current_token.memberships.select(:workspace_id)
      def find_workspace(id) = Workspace.where(id: workspace_ids).find(id)
      def find_project(id) = Project.where(workspace_id: workspace_ids).find(id)
      def find_speaker(id) = Speaker.where(workspace_id: workspace_ids).find(id)

      def find_workflow(id) = Workflow.kept.where(workspace_id: workspace_ids).find(id)

      def find_segment(id)
        Segment.kept.joins(track: :project).merge(Track.kept)
               .where(projects: { workspace_id: workspace_ids }).find(id)
      end

      def find_track(id)
        Track.kept.joins(:project).where(projects: { workspace_id: workspace_ids }).find(id)
      end

      # A 1-based position. Values past the end mean the end.
      def position_from(attributes)
        Integer(attributes[:position].to_s, 10).clamp(1, 1_000_000)
      rescue ArgumentError
        raise DomainError.new("invalid_request", "Position must be a whole number.", status: :bad_request)
      end

      def authorize_edit!(workspace_id)
        return if can_edit?(workspace_id)

        raise DomainError.new("forbidden", "Your role in this workspace is read-only.", status: :forbidden)
      end

      def authorize_manage!(workspace_id)
        return if membership_in(workspace_id).can_manage?

        raise DomainError.new("forbidden", "Only the owner of this workspace can do this.", status: :forbidden)
      end

      # Some steps wait for a person on purpose, so an application cannot take them.
      def require_person!
        return unless current_token&.key?

        raise DomainError.new("person_required", "An API key cannot do this. Sign in with your own token.", status: :forbidden)
      end

      def can_edit?(workspace_id) = membership_in(workspace_id).can_edit?
      def membership_in(workspace_id) = current_token.access(current_token.memberships.find_by!(workspace_id:))

      def paginate(scope)
        page = [ params.fetch(:page, 1).to_i, 1 ].max.clamp(1, 100_000)
        per_page = params.fetch(:per_page, 25).to_i.clamp(1, MAX_PER_PAGE)
        records = scope.limit(per_page + 1).offset((page - 1) * per_page).to_a
        @pagination = { page:, per_page:, has_more: records.size > per_page }
        records.first(per_page)
      end

      def render_data(data, status: :ok) = render(json: { data:, meta: @pagination }.compact, status:)

      def render_error(code, message, status, details: nil)
        response.set_header("Retry-After", "60") if status == :too_many_requests
        render json: { error: { code:, message:, details:, request_id: request.request_id }.compact }, status:
      end
    end
  end
end
