module Generations
  # Puts an earlier take of a segment back in use. If the text or speaker has changed since,
  # the segment reports its audio as stale.
  class Select
    def self.call(generation:, author:)
      unless generation.succeeded?
        raise DomainError.new("generation_not_succeeded", "Only a finished take can be used.")
      end

      Revisions::Commit.call(project: generation.segment.project, author:, operation: "generation.selected",
                             details: { generation_id: generation.id, segment_id: generation.segment_id }) do
        Segment.kept.find(generation.segment_id).tap { _1.update!(current_generation: generation) }
      end
    end
  end
end
