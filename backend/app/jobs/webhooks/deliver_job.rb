module Webhooks
  # Has a queue and a worker of its own, because a receiver that does not answer keeps it busy and
  # must not hold up audio.
  class DeliverJob < ApplicationJob
    queue_as :webhooks
    # Committed or rolled back together with the message, as in Generations::ExecuteJob.
    self.enqueue_after_transaction_commit = false

    def perform(delivery_id) = Deliver.call(delivery_id)
  end
end
