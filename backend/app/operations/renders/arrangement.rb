module Renders
  # Decides what a revision sounds like: which audio, with which effects, on which track and in
  # which order. Mixdown gives this its timing.
  class Arrangement
    Item = Data.define(:segment_id, :track_id, :track_name, :duck_db, :text, :spoken, :asset, :effects, :pause_ms, :outdated)

    # A list of tracks, each a list of items. Tracks without segments are left out. The effects of
    # an item are the segment's own, followed by its track's. Its text is what the audio says, which differs from the
    # segment's text while the audio is outdated. For uploaded audio, which is not `spoken`, it is a name.
    attr_reader :tracks

    def initialize(revision)
      states = Revisions::Snapshot.read(revision)["tracks"].reject { _1["segments"].empty? }
      generations = Generation.where(id: states.flat_map { _1["segments"] }.pluck("generation_id").compact).preload(:asset).index_by(&:id)
      uploads = Asset.where(id: states.flat_map { _1["segments"] }.pluck("uploaded_asset_id").compact).index_by(&:id)
      @tracks = states.map do |track|
        track["segments"].map { |state| item(state, track, generations[state["generation_id"]], uploads[state["uploaded_asset_id"]]) }
      end
    end

    def items = tracks.flatten
    def missing = items.select { _1.asset.nil? }
    def outdated = items.select(&:outdated)

    # The length of the longest track, estimated without processing anything.
    def duration_ms(gap_ms:)
      tracks.map { |items|
        items.each_with_index.sum { |item, index| length_ms(item) + (item.pause_ms || (index.zero? ? 0 : gap_ms)) }
      }.max.to_i
    end

    # The length of all files together, when each track or segment becomes one.
    def separate_duration_ms(files:, gap_ms:)
      files == "tracks" ? tracks.size * duration_ms(gap_ms:) : items.sum { length_ms(_1) }
    end

    private

    def item(state, track, generation, upload)
      outdated = generation && [ generation.text, generation.speaker_id ] != state.values_at("text", "speaker_id")
      Item.new(segment_id: state["id"], track_id: track["id"], track_name: track["name"], duck_db: track["duck_db"],
               text: generation&.text || state["text"], spoken: upload.nil?, asset: upload || generation&.asset,
               effects: state["effects"] + track["effects"], pause_ms: state["pause_before_ms"], outdated: outdated || false)
    end

    def length_ms(item)
      return 0 unless item.asset

      AudioProcessing::Effects.duration_ms(item.asset.duration_ms, item.effects)
    end
  end
end
