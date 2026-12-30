module AgentTools
  class SetPause < Base
    def description
      "Set the silence before a segment. On the first segment of a track it is when the track starts, " \
        "because all tracks start together. Leave out pause_ms to return to the usual gap."
    end

    def parameters
      { segment_id: { type: "string", description: "Segment ID" },
        pause_ms: { type: "integer", description: "Milliseconds, from 0 to 3600000", optional: true } }
    end

    def summary(run, args)
      label = run.label(args[:segment_id])
      args[:pause_ms] ? "Set the pause before #{label} to #{args[:pause_ms] / 1000.0} seconds" : "Use the usual pause before #{label}"
    end

    def call(run, args)
      Segments::Update.call(segment: run.segment(args[:segment_id]), author: run.author, attributes: { pause_before_ms: args[:pause_ms] })
    end
  end
end
