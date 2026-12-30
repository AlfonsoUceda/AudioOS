module Api
  module V1
    class WebhookDeliveriesController < BaseController
      rate_limit to: 20, within: 1.minute, by: :rate_limit_owner, only: :retry, with: -> {
        render_error("rate_limited", "Too many requests. Try again in a minute.", :too_many_requests)
      }

      def index
        endpoint = endpoints.find(params[:webhook_id])
        authorize_manage!(endpoint.workspace_id)
        render_data(paginate(endpoint.deliveries.order(created_at: :desc, id: :desc)).map { Presenter.webhook_delivery(_1) })
      end

      def retry
        delivery = WebhookDelivery.where(webhook_endpoint: endpoints).find(params[:id])
        authorize_manage!(delivery.webhook_endpoint.workspace_id)
        render_data(Presenter.webhook_delivery(Webhooks::Redeliver.call(delivery:)), status: :accepted)
      end

      private

      def endpoints = WebhookEndpoint.where(workspace_id: workspace_ids)
    end
  end
end
