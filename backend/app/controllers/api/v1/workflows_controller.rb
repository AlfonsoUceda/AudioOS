module Api
  module V1
    class WorkflowsController < BaseController
      def index
        workflows = find_workspace(params[:workspace_id]).workflows.order(created_at: :desc, id: :desc)
        render_data(paginate(workflows).map { Presenter.workflow(_1) })
      end

      def show = render_data(Presenter.workflow(find_workflow(params[:id])))

      def create
        workspace = find_workspace(params[:workspace_id])
        authorize_edit!(workspace.id)
        workflow = Workflows::Create.call(workspace:, author: current_user, name: nil, steps: nil, **workflow_params)
        render_data(Presenter.workflow(workflow), status: :created)
      end

      def update
        workflow = editable_workflow
        render_data(Presenter.workflow(Workflows::Update.call(workflow:, attributes: workflow_params)))
      end

      def destroy
        Workflows::Discard.call(workflow: editable_workflow)
        head :no_content
      end

      private

      def editable_workflow = find_workflow(params[:id]).tap { authorize_edit!(_1.workspace_id) }

      def workflow_params
        body = params.to_unsafe_h["workflow"]
        raise ActionController::ParameterMissing.new(:workflow) unless body.is_a?(Hash) && body.any?

        attributes = params.permit(workflow: [ :name, :description ])[:workflow].to_h.symbolize_keys
        # Workflows::Definition accepts only known steps and parameters.
        body.key?("steps") ? attributes.merge(steps: body["steps"]) : attributes
      end
    end
  end
end
