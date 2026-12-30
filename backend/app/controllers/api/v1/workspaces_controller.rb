module Api
  module V1
    class WorkspacesController < BaseController
      def index
        render_data(paginate(Workspace.where(id: workspace_ids).order(:created_at, :id)).map { Presenter.workspace(_1) })
      end

      def show = render_data(Presenter.workspace(find_workspace(params[:id])))

      def create
        workspace = Workspaces::Create.call(owner: current_user, name: params.expect(workspace: [ :name ])[:name])
        render_data(Presenter.workspace(workspace), status: :created)
      end
    end
  end
end
