module Generations
  # Retries are decided by Generations::Execute, which knows which failures are safe to repeat.
  class ExecuteJob < ApplicationJob
    # Enqueue inside the caller's transaction. The queue shares the primary database, so the job
    # and the generation are committed, or rolled back, together.
    self.enqueue_after_transaction_commit = false

    def perform(generation_id)
      correlation_id = Generation.where(id: generation_id).pick(:correlation_id)
      Rails.event.set_context(correlation_id:, job_id:)
      Execute.call(generation_id)
    ensure
      Rails.event.clear_context
    end
  end
end
