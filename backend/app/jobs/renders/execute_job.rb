module Renders
  class ExecuteJob < ApplicationJob
    # Committed or rolled back together with the render, as in Generations::ExecuteJob.
    self.enqueue_after_transaction_commit = false

    def perform(render_id)
      Rails.event.set_context(correlation_id: Render.where(id: render_id).pick(:correlation_id), job_id:)
      Execute.call(render_id)
    ensure
      Rails.event.clear_context
    end
  end
end
