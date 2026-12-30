module AgentTools
  # Where an effect tool works. See also OnTrack.
  module OnSegment
    def target = { segment_id: { type: "string", description: "Segment ID" } }

    private

    def target_type = "segment"
    def target_name(run, args) = run.label(args[:segment_id])
    def holder(run, args) = run.segment(args[:segment_id])
    def set(run, args, effects) = Segments::SetEffects.call(segment: holder(run, args), author: run.author, effects:)
  end
end
