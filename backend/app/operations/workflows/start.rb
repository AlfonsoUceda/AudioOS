module Workflows
  # Starts a workflow on a project. The run gets its own copy of the steps.
  class Start
    COPIED = %w[operation params condition on_failure retries].freeze

    def self.call(workflow:, project:, requester:, correlation_id: nil)
      run = One.active_per_project do
        workflow.with_lock do
          WorkflowRun.create!(workspace: project.workspace, project:, workflow:, workflow_version: workflow.version,
                              requested_by: requester, correlation_id:, wake_at: Time.current).tap do |record|
            workflow.steps.each.with_index(1) { |step, position| record.steps.create!(position:, **step.slice(*COPIED)) }
            AdvanceJob.perform_later(record.id)
          end
        end
      end
      Rails.event.notify("audioos.workflow_run.started", workflow_run_id: run.id, workflow_id: workflow.id,
                         version: run.workflow_version)
      run
    end
  end
end
