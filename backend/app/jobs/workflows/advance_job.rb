module Workflows
  class AdvanceJob < ApplicationJob
    # Committed or rolled back together with the run, as in Generations::ExecuteJob.
    self.enqueue_after_transaction_commit = false

    def perform(run_id)
      Rails.event.set_context(correlation_id: WorkflowRun.where(id: run_id).pick(:correlation_id), job_id:)
      Advance.call(run_id)
    ensure
      Rails.event.clear_context
    end
  end
end
