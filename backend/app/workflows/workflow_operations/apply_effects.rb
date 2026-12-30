module WorkflowOperations
  class ApplyEffects < Base
    include Selection

    def description = "Add effects to segments, or change the settings of effects they already have. Other effects stay."

    def normalize(params, workspace:)
      allow!(params, "effects", "only")
      effects = Effects::Normalize.call(params["effects"])
      refuse("Choose at least one effect.") if effects.empty?

      { "effects" => effects, "only" => normalize_selection(params["only"], workspace) }
    end

    def start(step, approval: nil)
      run = step.workflow_run
      segments = selected_segments(step)
      Revisions::Commit.call(project: run.project, author: run.requested_by, operation: "workflow.effects_applied",
                             details: { workflow_run_id: run.id }) do
        segments.each do |segment|
          Segments::SetEffects.call(segment:, author: run.requested_by, effects: merge(segment.effects, step.params["effects"]))
        end
      end
      Outcome.done(segments: segments.size)
    end

    private

    # An effect the segment already has keeps its place in the list.
    def merge(current, added)
      added = added.index_by { _1["type"] }
      current.map { added.delete(_1["type"]) || _1 } + added.values
    end
  end
end
