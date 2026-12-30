module Api
  module V1
    class GenerationsController < BaseController
      # Generations cost money, so cap how fast one user can request them.
      rate_limit to: 60, within: 1.minute, by: -> { current_user.id }, only: :create, with: -> {
        render_error("rate_limited", "Too many generation requests. Try again in a minute.", :too_many_requests)
      }

      def index
        generations = find_segment(params[:segment_id]).generations.order(created_at: :desc, id: :desc)
        render_data(paginate(generations).map { Presenter.generation(_1) })
      end

      def show
        render_data(Presenter.generation(find_generation))
      end

      def select
        generation = find_generation
        authorize_edit!(generation.workspace_id)
        render_data(Presenter.segment(Generations::Select.call(generation:, author: current_user)))
      end

      def create
        segment = find_segment(params[:segment_id])
        authorize_edit!(segment.project.workspace_id)
        result = Generations::Request.call(
          segment:, requester: current_user, idempotency_key:, correlation_id: request.request_id, **generation_params
        )
        render_data(Presenter.generation(result.generation), status: result.replayed ? :ok : :accepted)
      end

      private

      def find_generation = Generation.where(workspace_id: workspace_ids).find(params[:id])

      # Every field is optional, so the body may be empty.
      def generation_params
        return {} if params[:generation].blank?

        attributes = params.expect(generation: [ :provider, :model, options: {} ])
        { provider: attributes[:provider], model: attributes[:model], options: attributes[:options].to_h }
      end

      def idempotency_key
        key = request.headers["Idempotency-Key"].presence
        if key && key.length > 255
          raise DomainError.new("invalid_request", "Idempotency-Key is limited to 255 characters.", status: :bad_request)
        end

        key
      end
    end
  end
end
