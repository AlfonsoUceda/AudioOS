module AgentTools
  class MoveSegment < Base
    def description = "Move a segment within its track, or to another track. Its audio is kept."

    def parameters
      { segment_id: { type: "string", description: "Segment ID" },
        position: { type: "integer", description: "New place in the track, from 1. A value past the end means the end" },
        track_id: { type: "string", description: "Track ID, to move it to another track", optional: true } }
    end

    def summary(run, args)
      place = args[:track_id] ? "the track #{run.track(args[:track_id]).name}, " : ""
      "Move #{run.label(args[:segment_id])} to #{place}position #{args[:position]}"
    end

    def call(run, args)
      Segments::Move.call(segment: run.segment(args[:segment_id]), author: run.author, **args.slice(:position, :track_id))
    end
  end
end
