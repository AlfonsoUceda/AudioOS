module AgentTools
  class RemoveEffect < Base
    def description = "Take one effect off a segment."

    def parameters
      { segment_id: { type: "string", description: "Segment ID" }, effect: { type: "string", description: "Effect type" } }
    end

    def summary(run, args) = "Take the effect #{args[:effect].humanize(capitalize: false)} off #{run.label(args[:segment_id])}"

    def call(run, args)
      segment = run.segment(args[:segment_id])
      effects = segment.effects.reject { _1["type"] == args[:effect] }
      Segments::SetEffects.call(segment:, author: run.author, effects:)
    end
  end
end
