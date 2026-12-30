module Workflows
  # Stops a run. What it already did stays, and audio that is being generated still arrives.
  class Cancel
    def self.call(run:, user:)
      run.with_lock do
        raise DomainError.new("workflow_finished", "This run has already ended.", status: :conflict) unless run.active?

        End.call(run, "cancelled", cancelled_by: user)
      end
      run.reload
    end
  end
end
