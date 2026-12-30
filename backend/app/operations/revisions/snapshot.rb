module Revisions
  # Serializes a project's logical state. Bump VERSION when the shape changes; stored
  # snapshots are never rewritten.
  class Snapshot
    VERSION = 5

    def self.of(project)
      tracks = Track.kept.where(project_id: project.id).order(:position, :id)
                    .preload(segments: :current_generation)
      {
        "version" => VERSION,
        "project" => { "name" => project.name, "description" => project.description },
        "tracks" => tracks.map { |track| track_state(track) }
      }
    end

    # Reads a stored snapshot in the present shape. Version 1 had no effects,
    # version 2 had them only on segments, version 3 had no uploads, and version 4 had no
    # pauses or lowered tracks.
    def self.read(revision)
      snapshot = revision.snapshot
      return snapshot if snapshot["version"] == VERSION

      snapshot.merge("version" => VERSION, "tracks" => snapshot["tracks"].map { |track|
        { "effects" => [], "duck_db" => 0, **track, "segments" => track["segments"].map { |segment|
          { "effects" => [], "uploaded_asset_id" => nil, "pause_before_ms" => nil, **segment }
        } }
      })
    end

    def self.track_state(track)
      { "id" => track.id, "name" => track.name, "position" => track.position, "effects" => track.effects,
        "duck_db" => track.duck_db,
        "segments" => track.segments.map { |segment| segment_state(segment) } }
    end

    def self.segment_state(segment)
      { "id" => segment.id, "position" => segment.position, "text" => segment.text,
        "speaker_id" => segment.speaker_id, "effects" => segment.effects,
        "pause_before_ms" => segment.pause_before_ms,
        "generation_id" => segment.current_generation_id,
        "uploaded_asset_id" => segment.uploaded_asset_id, "asset_id" => segment.source_asset_id }
    end
    private_class_method :track_state, :segment_state
  end
end
