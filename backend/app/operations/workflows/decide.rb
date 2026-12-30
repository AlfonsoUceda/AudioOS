module Workflows
  # Records a person's answer to an approval, once.
  class Decide
    def self.approve(...) = new(...).approve
    def self.reject(...) = new(...).reject

    def initialize(approval:, user:, note: nil)
      @approval = approval
      @step = approval.workflow_step_run
      @run = step.workflow_run
      @user = user
      @note = note
    end

    # Goes on with the run. If the project changed so that the person would approve something they
    # did not see, asks again instead.
    def approve
      covered = decide do
        run.project.lock!
        covered = WorkflowOperations.fetch(step.operation).covered?(step, approval)
        covered ? record("approved") : approval.update!(status: "outdated")
        run.update!(status: "running", wake_at: Time.current)
        Advance.call(run.id, approval: (approval if covered))
        covered
      end
      return run.reload if covered

      raise DomainError.new("approval_outdated", "The project changed after this approval was requested. Review the new request.",
                            status: :conflict)
    end

    def reject
      decide do
        record("rejected")
        step.update!(status: "rejected", finished_at: Time.current)
        End.call(run, "rejected")
      end
      run.reload
    end

    private

    attr_reader :approval, :step, :run, :user, :note

    # The run is locked first, as everywhere else.
    def decide
      WorkflowRun.transaction do
        run.lock!
        approval.lock!
        unless approval.pending?
          raise DomainError.new("not_awaiting_approval", "This request is not waiting for approval.", status: :conflict)
        end

        yield
      end
    end

    def record(status)
      approval.update!(status:, decided_by: user, decided_at: Time.current, note:)
      Rails.event.notify("audioos.approval.#{status}", approval_id: approval.id, workflow_run_id: run.id, kind: approval.kind)
    end
  end
end
