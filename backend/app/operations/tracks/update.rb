module Tracks
  # Renames a track, or sets how much it is lowered while others sound.
  class Update
    def self.call(track:, author:, attributes:)
      project = track.project
      Revisions::Commit.call(project:, author:, operation: "track.updated", details: { track_id: track.id }) do
        project.all_tracks.kept.find(track.id).tap { _1.update!(attributes.slice(:name, :duck_db)) }
      end
    end
  end
end
