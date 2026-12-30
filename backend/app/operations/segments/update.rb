module Segments
  # Edits text, speaker, or the pause before the segment. Existing audio stays selected and is reported as stale until the
  # segment is generated again.
  class Update
    def self.call(segment:, author:, attributes:)
      project = segment.project
      Revisions::Commit.call(project:, author:, operation: "segment.updated", details: { segment_id: segment.id }) do
        segment = Segment.kept.find(segment.id)
        changes = attributes.slice(:text, :pause_before_ms)
        segment.require_speech! if attributes[:speaker_id]
        changes[:speaker] = SpeakerLookup.call(project, attributes[:speaker_id]) if attributes.key?(:speaker_id)
        segment.update!(changes)
        segment
      end
    end
  end
end
