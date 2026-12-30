module AgentTools
  class AddSegment < Base
    def description = "Add a segment to a track, at the end unless a position is given."

    def parameters
      { track_id: { type: "string", description: "Track ID" },
        text: { type: "string", description: "Text to speak" },
        speaker_id: { type: "string", description: "Speaker ID", optional: true },
        position: { type: "integer", description: "Place in the track, from 1", optional: true } }
    end

    def summary(run, args)
      speaker = args[:speaker_id] ? ", spoken by #{run.speaker(args[:speaker_id]).name}" : ""
      place = args[:position] ? ", at position #{args[:position]}" : ""
      "Add a segment to the track #{run.track(args[:track_id]).name}#{place}#{speaker}"
    end

    def call(run, args)
      Segments::Create.call(track: run.track(args[:track_id]), author: run.author, text: args[:text],
                            speaker_id: args[:speaker_id], position: args[:position])
    end
  end
end
