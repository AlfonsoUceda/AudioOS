module Api
  module V1
    # Only a workspace's owner sees and manages its keys. A key is never an owner, so it cannot make others.
    class ApiKeysController < BaseController
      rate_limit to: 20, within: 1.minute, by: :rate_limit_owner, only: :create, with: -> {
        render_error("rate_limited", "Too many new keys. Try again in a minute.", :too_many_requests)
      }

      def index
        keys = managed_workspace.api_keys.active.order(created_at: :desc, id: :desc)
        render_data(paginate(keys).map { Presenter.api_key(_1) })
      end

      def create
        workspace = managed_workspace
        name, role, expires_on = params.expect(api_key: %i[name role expires_on]).values_at(:name, :role, :expires_on)
        key, token = ApiKeys::Create.call(workspace:, author: current_user, name:, role:, expires_on:)
        render_data(Presenter.api_key(key).merge(token:), status: :created)
      end

      def destroy
        key = ApiToken.active.where(workspace_id: workspace_ids).find(params[:id])
        authorize_manage!(key.workspace_id)
        key.update!(revoked_at: Time.current)
        head :no_content
      end

      private

      def managed_workspace = find_workspace(params[:workspace_id]).tap { authorize_manage!(_1.id) }
    end
  end
end
