module Segments
  # Adds the lines of a script to a track in one revision, so that restoring undoes all of them.
  # Reading names out of the script is up to the client, because only a person can settle doubts.
  class AddScript
    MAX_LINES = 500

    # lines: [ { text:, speaker_id: } ], in order. Without a position, they go at the end.
    def self.call(track:, author:, lines:, position: nil)
      raise DomainError.new("invalid_script", "A script needs from 1 to #{MAX_LINES} lines.") unless lines.size.between?(1, MAX_LINES)

      project = track.project
      Revisions::Commit.call(project:, author:, operation: "script.added", details: { track_id: track.id, lines: lines.size }) do
        # Re-read under the project lock: a restore may have just discarded the track.
        track = project.all_tracks.kept.find(track.id)
        existing = track.all_segments.kept.order(:position, :id).to_a
        before = existing.shift(((position || existing.size + 1) - 1).clamp(0, existing.size))
        speakers = Hash.new { |found, id| found[id] = SpeakerLookup.call(project, id) }
        added = lines.map.with_index(before.size + 1) do |line, place|
          track.all_segments.create!(text: line[:text], speaker: speakers[line[:speaker_id]], position: place)
        end
        existing.each.with_index(before.size + added.size + 1) { |segment, place| segment.update!(position: place) }
        added
      end
    end
  end
end
