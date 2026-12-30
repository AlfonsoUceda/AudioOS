module Segments
  class Create
    def self.call(track:, author:, text:, speaker_id: nil)
      project = track.project
      Revisions::Commit.call(project:, author:, operation: "segment.created") do
        # Re-read under the project lock: a restore may have just discarded the track.
        track = project.all_tracks.kept.find(track.id)
        track.all_segments.create!(
          text:, speaker: SpeakerLookup.call(project, speaker_id),
          position: track.all_segments.kept.maximum(:position).to_i + 1
        )
      end
    end
  end
end
