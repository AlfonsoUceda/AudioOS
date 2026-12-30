module Segments
  # Moves a segment within its track, or to another track of the same project.
  class Move
    def self.call(segment:, author:, position:, track_id: nil)
      project = segment.project
      Revisions::Commit.call(project:, author:, operation: "segment.moved", details: { segment_id: segment.id }) do
        segment = Segment.kept.find(segment.id)
        track = project.all_tracks.kept.find_by(id: track_id || segment.track_id) ||
          raise(DomainError.new("track_not_found", "The track does not exist in this project."))
        segment.track = track
        Reorder.call(record: segment, siblings: track.all_segments.kept, position:)
        Effects::Prepare.call(segment) # Another track can have other effects.
        segment
      end
    end
  end
end
