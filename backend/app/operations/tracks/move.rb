module Tracks
  class Move
    def self.call(track:, author:, position:)
      project = track.project
      Revisions::Commit.call(project:, author:, operation: "track.moved", details: { track_id: track.id }) do
        track = project.all_tracks.kept.find(track.id)
        Reorder.call(record: track, siblings: project.all_tracks.kept, position:)
        track
      end
    end
  end
end
