module AgentTools
  class AddSegment < Base
    def description = "Add a segment at the end of a track."

    def parameters
      { track_id: { type: "string", description: "Track ID" },
        text: { type: "string", description: "Text to speak" },
        speaker_id: { type: "string", description: "Speaker ID", optional: true } }
    end

    def summary(run, args)
      speaker = args[:speaker_id] ? ", spoken by #{run.speaker(args[:speaker_id]).name}" : ""
      "Add a segment to the track #{run.track(args[:track_id]).name}#{speaker}"
    end

    def call(run, args)
      Segments::Create.call(track: run.track(args[:track_id]), author: run.author, text: args[:text],
                            speaker_id: args[:speaker_id])
    end
  end
end
