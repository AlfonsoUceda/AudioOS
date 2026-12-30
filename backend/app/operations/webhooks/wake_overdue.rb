module Webhooks
  # Finds messages whose job was lost, for example because the worker died.
  class WakeOverdue
    OVERDUE_AFTER = 1.minute

    def self.call
      WebhookDelivery.where(status: "pending", next_attempt_at: ...OVERDUE_AFTER.ago).ids.each { DeliverJob.perform_later(_1) }
    end
  end
end
