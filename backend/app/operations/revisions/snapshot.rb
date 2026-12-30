module Revisions
  # Serializes a project's logical state. Bump VERSION when the shape changes; stored
  # snapshots are never rewritten.
  class Snapshot
    VERSION = 1

    def self.of(project)
      tracks = Track.kept.where(project_id: project.id).order(:position, :id)
                    .preload(segments: :current_generation)
      {
        "version" => VERSION,
        "project" => { "name" => project.name, "description" => project.description },
        "tracks" => tracks.map { |track| track_state(track) }
      }
    end

    def self.track_state(track)
      { "id" => track.id, "name" => track.name, "position" => track.position,
        "segments" => track.segments.map { |segment| segment_state(segment) } }
    end

    def self.segment_state(segment)
      { "id" => segment.id, "position" => segment.position, "text" => segment.text,
        "speaker_id" => segment.speaker_id,
        "generation_id" => segment.current_generation_id,
        "asset_id" => segment.current_generation&.asset_id }
    end
    private_class_method :track_state, :segment_state
  end
end
