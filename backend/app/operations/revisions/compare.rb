module Revisions
  # Lists what changed between two revisions of the same project, down to segment fields.
  class Compare
    def self.call(from:, to:)
      a = Snapshot.read(from)
      b = Snapshot.read(to)
      {
        from: from.number,
        to: to.number,
        project: field_changes(a["project"], b["project"]),
        tracks: changes(tracks(a), tracks(b)),
        segments: changes(segments(a), segments(b))
      }
    end

    # Whether two revisions differ in nothing but the audio in use.
    def self.same_content?(from, to) = without_audio(Snapshot.read(from)) == without_audio(Snapshot.read(to))

    def self.without_audio(snapshot)
      snapshot.merge("tracks" => snapshot["tracks"].map { |track|
        track.merge("segments" => track["segments"].map { _1.except("generation_id", "asset_id") })
      })
    end

    def self.tracks(snapshot)
      snapshot["tracks"].to_h { |track| [ track["id"], track.except("id", "segments") ] }
    end

    def self.segments(snapshot)
      snapshot["tracks"].flat_map { |track|
        track["segments"].map { |segment| [ segment["id"], segment.except("id").merge("track_id" => track["id"]) ] }
      }.to_h
    end

    def self.changes(before, after)
      {
        added: (after.keys - before.keys).map { |id| { id:, **after[id].symbolize_keys } },
        removed: (before.keys - after.keys).map { |id| { id:, **before[id].symbolize_keys } },
        changed: (before.keys & after.keys).filter_map { |id|
          fields = field_changes(before[id], after[id])
          { id:, fields: } if fields.any?
        }
      }
    end

    def self.field_changes(before, after)
      (before.keys | after.keys).reject { |key| before[key] == after[key] }
                                .to_h { |key| [ key, { from: before[key], to: after[key] } ] }
    end
    private_class_method :without_audio, :tracks, :segments, :changes, :field_changes
  end
end
