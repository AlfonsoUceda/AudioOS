module Api
  module V1
    # Only a workspace's owner decides where its events are sent.
    class WebhooksController < BaseController
      rate_limit to: 20, within: 1.minute, by: :rate_limit_owner, only: %i[create test], with: -> {
        render_error("rate_limited", "Too many requests. Try again in a minute.", :too_many_requests)
      }

      def index
        webhooks = managed_workspace.webhook_endpoints.order(created_at: :desc, id: :desc)
        render_data(paginate(webhooks).map { Presenter.webhook(_1) })
      end

      def show = render_data(Presenter.webhook(webhook))

      def create
        workspace = managed_workspace
        url, events = params.expect(webhook: [ :url, events: [] ]).values_at(:url, :events)
        created = Webhooks::Create.call(workspace:, author: current_user, url:, events:)
        render_data(Presenter.webhook(created).merge(secret: created.secret), status: :created)
      end

      def update
        webhook.with_lock do
          attributes = params.expect(webhook: [ :url, :enabled, events: [] ])
          webhook.update!(attributes.slice(:url, :events))
          case attributes[:enabled]
          when true then webhook.enable
          when false then webhook.disable("owner") if webhook.enabled?
          end
        end
        render_data(Presenter.webhook(webhook))
      end

      def destroy
        webhook.destroy!
        head :no_content
      end

      def test = render_data(Presenter.webhook_delivery(Webhooks::SendTest.call(endpoint: webhook)), status: :accepted)

      private

      def managed_workspace = find_workspace(params[:workspace_id]).tap { authorize_manage!(_1.id) }

      def webhook
        @webhook ||= WebhookEndpoint.where(workspace_id: workspace_ids).find(params[:id]).tap { authorize_manage!(_1.workspace_id) }
      end
    end
  end
end
