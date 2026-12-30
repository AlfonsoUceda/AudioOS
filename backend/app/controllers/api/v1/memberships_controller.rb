module Api
  module V1
    # Only a workspace's owner sees and manages who is in it.
    class MembershipsController < BaseController
      def index
        workspace = find_workspace(params[:workspace_id])
        authorize_manage!(workspace.id)
        render_data(paginate(workspace.memberships.includes(:user).order(:created_at, :id)).map { Presenter.membership(_1) })
      end

      def update
        membership = managed_membership
        role = params.expect(membership: [ :role ])[:role].to_s
        render_data(Presenter.membership(Memberships::Change.call(membership:, role:)))
      end

      def destroy
        Memberships::Change.call(membership: managed_membership, role: nil)
        head :no_content
      end

      private

      def managed_membership
        Membership.where(workspace_id: workspace_ids).find(params[:id]).tap { authorize_manage!(_1.workspace_id) }
      end
    end
  end
end
