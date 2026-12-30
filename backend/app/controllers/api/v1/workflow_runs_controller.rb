module Api
  module V1
    class WorkflowRunsController < BaseController
      rate_limit to: 20, within: 1.minute, by: -> { current_user.id }, only: %i[create retry], with: -> {
        render_error("rate_limited", "Too many workflow runs. Try again in a minute.", :too_many_requests)
      }

      def index
        runs = find_project(params[:project_id]).workflow_runs.preload(:workflow, steps: :approvals)
        render_data(paginate(runs.order(created_at: :desc, id: :desc)).map { Presenter.workflow_run(_1) })
      end

      def show = render_data(Presenter.workflow_run(find_run))

      def create
        project = find_project(params[:project_id])
        authorize_edit!(project.workspace_id)
        workflow = project.workspace.workflows.find_by(id: params.expect(workflow_run: [ :workflow_id ])[:workflow_id]) ||
          raise(DomainError.new("workflow_not_found", "The workflow does not exist in this workspace."))
        run = Workflows::Start.call(workflow:, project:, requester: current_user, correlation_id: request.request_id)
        render_data(Presenter.workflow_run(run), status: :accepted)
      end

      def retry = render_data(Presenter.workflow_run(Workflows::Retry.call(run: editable_run)), status: :accepted)
      def cancel = render_data(Presenter.workflow_run(Workflows::Cancel.call(run: editable_run, user: current_user)))

      private

      def find_run = WorkflowRun.where(workspace_id: workspace_ids).find(params[:id])
      def editable_run = find_run.tap { authorize_edit!(_1.workspace_id) }
    end
  end
end
