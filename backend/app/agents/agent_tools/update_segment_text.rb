module AgentTools
  class UpdateSegmentText < Base
    def description = "Replace the whole text of a segment. Its audio becomes out of date until generated again."

    def parameters
      { segment_id: { type: "string", description: "Segment ID" },
        text: { type: "string", description: "The complete new text" } }
    end

    def summary(run, args) = "Change the text of #{run.label(args[:segment_id])}"

    def call(run, args)
      Segments::Update.call(segment: run.segment(args[:segment_id]), author: run.author, attributes: args.slice(:text))
    end
  end
end
