module Segments
  class Discard
    def self.call(segment:, author:)
      Revisions::Commit.call(project: segment.project, author:, operation: "segment.discarded",
                             details: { segment_id: segment.id }) do
        Segment.kept.find(segment.id).update!(discarded_at: Time.current)
      end
    end
  end
end
