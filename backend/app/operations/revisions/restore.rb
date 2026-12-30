module Revisions
  # Brings a project back to an earlier revision by recording a new one. History is never
  # rewritten, and restored segments point at their original audio, so nothing is regenerated.
  class Restore
    def self.call(revision:, author:)
      project = revision.project
      Commit.call(project:, author:, operation: "project.restored", details: { restored_from: revision.number }) do
        apply(project, Snapshot.read(revision))
        project
      end
    end

    def self.apply(project, snapshot)
      now = Time.current
      project.update!(snapshot["project"])
      tracks = project.all_tracks.index_by(&:id)
      segments = Segment.where(track_id: tracks.keys).index_by(&:id)

      snapshot["tracks"].each do |track_state|
        tracks.delete(track_state["id"]).update!(track_state.slice("name", "position", "effects", "duck_db").merge(discarded_at: nil))
        track_state["segments"].each do |state|
          segment = segments.delete(state["id"])
          segment.update!(
            track_id: track_state["id"], position: state["position"], text: state["text"],
            speaker_id: state["speaker_id"], current_generation_id: state["generation_id"],
            uploaded_asset_id: state["uploaded_asset_id"], pause_before_ms: state["pause_before_ms"],
            effects: state["effects"], discarded_at: nil
          )
          Effects::Prepare.call(segment)
        end
      end

      # Whatever the snapshot did not mention was not part of the project at that point.
      (tracks.values + segments.values).reject(&:discarded?).each { _1.update!(discarded_at: now) }
    end
    private_class_method :apply
  end
end
