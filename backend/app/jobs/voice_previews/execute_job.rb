module VoicePreviews
  class ExecuteJob < ApplicationJob
    # Committed or rolled back together with the request, as in Generations::ExecuteJob.
    self.enqueue_after_transaction_commit = false

    def perform(preview_id)
      Rails.event.set_context(job_id:)
      Execute.call(preview_id)
    ensure
      Rails.event.clear_context
    end
  end
end
