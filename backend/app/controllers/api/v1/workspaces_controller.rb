module Api
  module V1
    class WorkspacesController < BaseController
      def index
        memberships = current_token.memberships.joins(:workspace).includes(:workspace).order("workspaces.created_at", "workspaces.id")
        render_data(paginate(memberships).map { Presenter.workspace(_1.workspace, membership: current_token.access(_1)) })
      end

      def show
        workspace = find_workspace(params[:id])
        render_data(Presenter.workspace(workspace, membership: membership_in(workspace.id)))
      end

      def create
        require_person!
        workspace = Workspaces::Create.call(owner: current_user, name: params.expect(workspace: [ :name ])[:name])
        render_data(Presenter.workspace(workspace, membership: membership_in(workspace.id)), status: :created)
      end

      # Null removes the limit, so leaving it out is refused instead of being read as null.
      def update
        workspace = find_workspace(params[:id])
        authorize_manage!(workspace.id)
        micros = params.expect(workspace: [ :monthly_limit_micros ]).fetch(:monthly_limit_micros)
        Workspaces::SetSpendingLimit.call(workspace:, micros:)
        render_data(Presenter.workspace(workspace, membership: membership_in(workspace.id)))
      end
    end
  end
end
