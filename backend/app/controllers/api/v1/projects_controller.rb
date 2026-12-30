module Api
  module V1
    class ProjectsController < BaseController
      def index
        projects = find_workspace(params[:workspace_id]).projects.order(created_at: :desc, id: :desc)
        render_data(paginate(projects).map { Presenter.project(_1) })
      end

      def show = render_data(Presenter.project_with_content(find_project(params[:id])))

      def create
        workspace = find_workspace(params[:workspace_id])
        authorize_edit!(workspace.id)
        attributes = project_params
        project = Projects::Create.call(workspace:, author: current_user, name: attributes[:name],
                                        description: attributes[:description])
        render_data(Presenter.project(project), status: :created)
      end

      def update
        project = find_project(params[:id])
        authorize_edit!(project.workspace_id)
        render_data(Presenter.project(Projects::Update.call(project:, author: current_user, attributes: project_params)))
      end

      private

      def project_params = params.expect(project: [ :name, :description ])
    end
  end
end
