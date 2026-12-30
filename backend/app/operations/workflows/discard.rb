module Workflows
  # Hides a workflow. It is not deleted, because runs refer to it.
  class Discard
    def self.call(workflow:) = workflow.update!(discarded_at: Time.current)
  end
end
