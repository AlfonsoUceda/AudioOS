module Tracks
  # Replaces the effects that every segment of a track gets after its own.
  class SetEffects
    def self.call(track:, author:, effects:)
      effects = Effects::Normalize.call(effects, target: "track")
      project = track.project
      Revisions::Commit.call(project:, author:, operation: "track.effects_changed", details: { track_id: track.id }) do
        project.all_tracks.kept.find(track.id).tap do |current|
          current.update!(effects:)
          current.segments.preload(:uploaded_asset, current_generation: :asset).each { Effects::Prepare.call(_1) }
        end
      end
    end
  end
end
