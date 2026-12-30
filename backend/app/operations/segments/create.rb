module Segments
  # Adds a segment to a track, at the end unless it has a position: speech from a text, or uploaded audio, whose text is its
  # name. Without a text, an upload is named after its file.
  class Create
    def self.call(track:, author:, text: nil, speaker_id: nil, asset_id: nil, pause_before_ms: nil, position: nil)
      project = track.project
      Revisions::Commit.call(project:, author:, operation: "segment.created") do
        # Re-read under the project lock: a restore may have just discarded the track.
        track = project.all_tracks.kept.find(track.id)
        upload = upload(project, asset_id)
        segment = track.all_segments.new(
          text: text.presence || upload&.provenance&.fetch("filename"), uploaded_asset: upload, pause_before_ms:,
          position: track.all_segments.kept.maximum(:position).to_i + 1
        )
        segment.require_speech! if speaker_id
        segment.speaker = SpeakerLookup.call(project, speaker_id)
        segment.save!
        Reorder.call(record: segment, siblings: track.all_segments.kept, position:) if position
        segment.tap { Effects::Prepare.call(_1) } # An upload has audio at once, and the track can have effects.
      end
    end

    def self.upload(project, id)
      return if id.nil?

      Asset.find_by(id:, workspace_id: project.workspace_id, kind: "uploaded_audio") ||
        raise(DomainError.new("asset_not_found", "The uploaded file does not exist in this workspace."))
    end
    private_class_method :upload
  end
end
