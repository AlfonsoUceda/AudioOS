module Api
  module V1
    class ProjectsController < BaseController
      def index
        workspace = find_workspace(params[:workspace_id])
        can_edit = can_edit?(workspace.id)
        projects = workspace.projects.order(created_at: :desc, id: :desc)
        render_data(paginate(projects).map { Presenter.project(_1, can_edit:) })
      end

      def show
        project = find_project(params[:id])
        render_data(Presenter.project_with_content(project, can_edit: can_edit?(project.workspace_id)))
      end

      def create
        workspace = find_workspace(params[:workspace_id])
        authorize_edit!(workspace.id)
        attributes = project_params
        project = Projects::Create.call(workspace:, author: current_user, name: attributes[:name],
                                        description: attributes[:description])
        render_data(Presenter.project(project, can_edit: true), status: :created)
      end

      def update
        project = find_project(params[:id])
        authorize_edit!(project.workspace_id)
        project = Projects::Update.call(project:, author: current_user, attributes: project_params)
        render_data(Presenter.project(project, can_edit: true))
      end

      private

      def project_params = params.expect(project: [ :name, :description ])
    end
  end
end
