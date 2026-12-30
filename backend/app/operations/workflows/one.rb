module Workflows
  # Two runs changing the same project would work against each other. The database enforces the limit.
  module One
    def self.active_per_project
      WorkflowRun.transaction(requires_new: true) { yield }
    rescue ActiveRecord::RecordNotUnique
      raise DomainError.new("workflow_active", "Another workflow is active on this project. Finish or cancel it first.",
                            status: :conflict)
    end
  end
end
