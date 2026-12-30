module Workflows
  # Ends a run early, with everything it still had to do. Call it while holding the run's lock.
  class End
    def self.call(run, status, **attributes)
      now = Time.current
      Approval.where(workflow_step_run: run.steps, status: "pending").update_all(status: "cancelled", updated_at: now)
      run.steps.where(status: WorkflowStepRun::UNFINISHED).update_all(status: "cancelled", finished_at: now, updated_at: now)
      run.update!(status:, wake_at: nil, finished_at: now, **attributes)
      Webhooks::Publish.workflow_run(run)
      Rails.event.notify("audioos.workflow_run.#{status}", workflow_run_id: run.id)
    end
  end
end
