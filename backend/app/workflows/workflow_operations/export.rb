module WorkflowOperations
  class Export < Base
    def description = "Export the project as one audio file, or as a ZIP with a file per track or segment. Every segment needs up-to-date audio."
    def repeatable? = true

    def normalize(params, workspace:)
      allow!(params, *Renders::Settings::DEFAULTS.keys.map(&:to_s))
      Renders::Settings.call(params).stringify_keys
    end

    def start(step, approval: nil)
      run = step.workflow_run
      report(Renders::Request.call(project: run.project, requester: run.requested_by, settings: step.params,
                                   correlation_id: run.correlation_id).render)
    end

    def check(step) = report(Render.find(step.output["render_id"]))

    private

    def report(render)
      return Outcome.failed(render.error_code, render.error_message) if render.failed?

      output = { render_id: render.id, revision: render.project_revision.number }
      render.succeeded? ? Outcome.done(**output, asset_id: render.asset_id) : Outcome.waiting(**output)
    end
  end
end
