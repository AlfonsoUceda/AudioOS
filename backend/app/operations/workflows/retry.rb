module Workflows
  # Continues a failed run from the step that failed. A step that costs money asks for approval again.
  class Retry
    def self.call(run:)
      One.active_per_project do
        run.lock!
        raise DomainError.new("workflow_not_failed", "Only a failed run can be continued.", status: :conflict) unless run.failed?

        run.steps.where(status: "failed", on_failure: "stop").sole
           .update!(status: "pending", attempts: 0, output: {}, error_code: nil, error_message: nil, finished_at: nil)
        run.update!(status: "running", wake_at: Time.current, finished_at: nil)
        AdvanceJob.perform_later(run.id)
      end
      Rails.event.notify("audioos.workflow_run.retried", workflow_run_id: run.id)
      run.reload
    end
  end
end
