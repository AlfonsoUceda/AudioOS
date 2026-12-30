module Agents
  class DraftPlanJob < ApplicationJob
    # Enqueue inside the caller's transaction, like Generations::ExecuteJob.
    self.enqueue_after_transaction_commit = false

    def perform(session_id)
      Rails.event.set_context(correlation_id: AgentSession.where(id: session_id).pick(:correlation_id), job_id:)
      DraftPlan.call(session_id)
    ensure
      Rails.event.clear_context
    end
  end
end
