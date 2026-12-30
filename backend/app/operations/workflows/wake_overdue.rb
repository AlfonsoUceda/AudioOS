module Workflows
  # Finds runs whose job was lost, for example because the worker died.
  class WakeOverdue
    OVERDUE_AFTER = 1.minute

    def self.call
      WorkflowRun.where(status: "running", wake_at: ...OVERDUE_AFTER.ago).ids.each { AdvanceJob.perform_later(_1) }
    end
  end
end
