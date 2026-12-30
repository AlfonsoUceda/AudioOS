module AgentTools
  class RemoveSegment < Base
    def description = "Remove a segment. Restoring an earlier revision brings it back."
    def parameters = { segment_id: { type: "string", description: "Segment ID" } }
    def summary(run, args) = "Remove #{run.label(args[:segment_id])}"
    def call(run, args) = Segments::Discard.call(segment: run.segment(args[:segment_id]), author: run.author)
  end
end
