module Api
  module V1
    class InvitationsController < BaseController
      # Whoever has the link may read and use it, signed in or not. Its token travels in the body,
      # because addresses end up in logs.
      PUBLIC = %w[lookup accept].freeze

      rate_limit to: 20, within: 1.minute, only: PUBLIC, with: -> { too_many }
      rate_limit to: 20, within: 1.minute, by: :rate_limit_owner, only: :create, with: -> { too_many }

      def index
        invitations = managed_workspace.invitations.pending.order(created_at: :desc, id: :desc)
        render_data(paginate(invitations).map { Presenter.invitation(_1) })
      end

      def create
        workspace = managed_workspace
        email, role = params.expect(invitation: %i[email role]).values_at(:email, :role)
        invitation, token = Invitations::Create.call(workspace:, author: current_user, email:, role:)
        render_data(Presenter.invitation(invitation).merge(token:), status: :created)
      end

      def destroy
        invitation = Invitation.where(workspace_id: workspace_ids).find(params[:id])
        authorize_manage!(invitation.workspace_id)
        invitation.with_lock { invitation.update!(revoked_at: Time.current) if invitation.accepted_at.nil? && invitation.revoked_at.nil? }
        head :no_content
      end

      def lookup = render_data(Presenter.invitation_offer(Invitation.find_open!(link[:token])))

      def accept
        require_person!
        result = Invitations::Accept.call(token: link[:token], user: current_user, name: link[:name])
        render_data({ workspace_id: result.workspace.id, token: result.token })
      end

      private

      def authenticate
        super unless action_name.in?(PUBLIC) && request.authorization.blank?
      end

      def link = params.expect(invitation: %i[token name])

      def managed_workspace = find_workspace(params[:workspace_id]).tap { authorize_manage!(_1.id) }
      def too_many = render_error("rate_limited", "Too many requests. Try again in a minute.", :too_many_requests)
    end
  end
end
