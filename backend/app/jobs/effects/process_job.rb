module Effects
  class ProcessJob < ApplicationJob
    # Committed or rolled back together with the change that needs it, as in Generations::ExecuteJob.
    self.enqueue_after_transaction_commit = false

    def perform(take_id)
      Rails.event.set_context(correlation_id: ProcessedTake.where(id: take_id).pick(:correlation_id), job_id:)
      Process.call(take_id)
    ensure
      Rails.event.clear_context
    end
  end
end
