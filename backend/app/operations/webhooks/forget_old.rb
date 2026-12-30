module Webhooks
  # The record of what was sent is for finding problems, so it is not kept for ever.
  class ForgetOld
    KEEP_FOR = 30.days

    def self.call = WebhookDelivery.where(finished_at: ...KEEP_FOR.ago).delete_all
  end
end
