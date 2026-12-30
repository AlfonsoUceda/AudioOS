module Tracks
  class Update
    def self.call(track:, author:, name:)
      project = track.project
      Revisions::Commit.call(project:, author:, operation: "track.updated", details: { track_id: track.id }) do
        project.all_tracks.kept.find(track.id).tap { _1.update!(name:) }
      end
    end
  end
end
