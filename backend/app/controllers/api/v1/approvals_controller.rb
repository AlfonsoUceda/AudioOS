module Api
  module V1
    class ApprovalsController < BaseController
      def index
        approvals = find_workspace(params[:workspace_id]).approvals.preload(:workflow_step_run).order(created_at: :desc, id: :desc)
        approvals = approvals.where(status: params[:status].to_s) if params[:status].present?
        render_data(paginate(approvals).map { Presenter.approval(_1) })
      end

      # Both return the workflow run, which may have moved on.
      def approve = render_data(Presenter.workflow_run(Workflows::Decide.approve(**decision)))
      def reject = render_data(Presenter.workflow_run(Workflows::Decide.reject(**decision)))

      private

      def decision
        require_person!
        approval = Approval.where(workspace_id: workspace_ids).find(params[:id])
        authorize_edit!(approval.workspace_id)
        { approval:, user: current_user, note: params.permit(approval: [ :note ]).dig(:approval, :note) }
      end
    end
  end
end
