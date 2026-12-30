module Tracks
  # Takes a track and its segments out of the project. Restoring a revision brings them back.
  class Discard
    def self.call(track:, author:)
      project = track.project
      Revisions::Commit.call(project:, author:, operation: "track.discarded", details: { track_id: track.id }) do
        now = Time.current
        track = project.all_tracks.kept.find(track.id)
        track.all_segments.kept.each { _1.update!(discarded_at: now) }
        track.update!(discarded_at: now)
      end
    end
  end
end
