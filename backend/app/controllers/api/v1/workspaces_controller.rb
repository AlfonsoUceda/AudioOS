module Api
  module V1
    class WorkspacesController < BaseController
      def index
        memberships = current_user.memberships.joins(:workspace).includes(:workspace).order("workspaces.created_at", "workspaces.id")
        render_data(paginate(memberships).map { Presenter.workspace(_1.workspace, membership: _1) })
      end

      def show
        workspace = find_workspace(params[:id])
        render_data(Presenter.workspace(workspace, membership: membership_in(workspace.id)))
      end

      def create
        workspace = Workspaces::Create.call(owner: current_user, name: params.expect(workspace: [ :name ])[:name])
        render_data(Presenter.workspace(workspace, membership: membership_in(workspace.id)), status: :created)
      end
    end
  end
end
