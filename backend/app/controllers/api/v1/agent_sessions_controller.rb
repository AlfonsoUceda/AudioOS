module Api
  module V1
    class AgentSessionsController < BaseController
      # Planning may call a paid model, and one plan can queue many generations.
      rate_limit to: 20, within: 1.minute, by: :rate_limit_owner, only: :create, with: -> {
        render_error("rate_limited", "Too many requests to the agent. Try again in a minute.", :too_many_requests)
      }

      def index
        sessions = find_project(params[:project_id]).agent_sessions.order(created_at: :desc, id: :desc)
        render_data(paginate(sessions).map { Presenter.agent_session(_1) })
      end

      def show = render_data(Presenter.agent_session(find_session))

      def create
        project = find_project(params[:project_id])
        authorize_edit!(project.workspace_id)
        attributes = params.expect(agent_session: [ :instruction, :focus_segment_id, :model ])
        session = Agents::Request.call(
          project:, requester: current_user, instruction: attributes[:instruction],
          focus_segment_id: attributes[:focus_segment_id].presence, model: attributes[:model].presence,
          correlation_id: request.request_id
        )
        render_data(Presenter.agent_session(session), status: :accepted)
      end

      def approve
        render_data(Presenter.agent_session(Agents::Approve.call(session: session_to_decide, approver: current_user)))
      end

      def reject
        render_data(Presenter.agent_session(Agents::Reject.call(session: session_to_decide, reviewer: current_user)))
      end

      private

      def find_session
        AgentSession.joins(:project).where(projects: { workspace_id: workspace_ids }).find(params[:id])
      end

      def session_to_decide
        require_person!
        find_session.tap { authorize_edit!(_1.project.workspace_id) }
      end
    end
  end
end
