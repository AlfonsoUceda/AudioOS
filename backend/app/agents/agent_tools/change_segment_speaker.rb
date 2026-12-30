module AgentTools
  class ChangeSegmentSpeaker < Base
    def description = "Give a segment to another speaker. Its audio becomes out of date until generated again."

    def parameters
      { segment_id: { type: "string", description: "Segment ID" },
        speaker_id: { type: "string", description: "Speaker ID" } }
    end

    def summary(run, args) = "Give #{run.label(args[:segment_id])} to #{run.speaker(args[:speaker_id]).name}"

    def call(run, args)
      Segments::Update.call(segment: run.segment(args[:segment_id]), author: run.author,
                            attributes: args.slice(:speaker_id))
    end
  end
end
