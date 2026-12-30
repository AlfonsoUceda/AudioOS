module Webhooks
  # Sends a message that was given up, or already received, once more, with the same id.
  class Redeliver
    def self.call(delivery:)
      delivery.with_lock do
        Webhooks.ensure_enabled!(delivery.webhook_endpoint)
        next delivery if delivery.pending?

        delivery.update!(status: "pending", attempts: 0, next_attempt_at: Time.current, finished_at: nil)
        DeliverJob.perform_later(delivery.id)
      end
      delivery
    end
  end
end
