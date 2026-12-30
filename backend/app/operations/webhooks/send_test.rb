module Webhooks
  # Sends a harmless message, so its owner can see whether the other side receives and accepts it.
  class SendTest
    EVENT = "webhook.test"

    def self.call(endpoint:)
      endpoint.with_lock do
        Webhooks.ensure_enabled!(endpoint)
        WebhookDelivery.queue!(endpoint, EVENT, { workspace_id: endpoint.workspace_id })
      end
    end
  end
end
