module Renders
  # Decides what a revision sounds like: which audio, with which effects, on which track and in
  # which order. Mixdown gives this its timing.
  class Arrangement
    Item = Data.define(:segment_id, :asset, :effects, :outdated)

    # A list of tracks, each a list of items. Tracks without segments are left out. The effects of
    # an item are the segment's own, followed by its track's.
    attr_reader :tracks

    def initialize(revision)
      states = Revisions::Snapshot.read(revision)["tracks"].reject { _1["segments"].empty? }
      generations = Generation.where(id: states.flat_map { _1["segments"] }.pluck("generation_id").compact).preload(:asset).index_by(&:id)
      @tracks = states.map do |track|
        track["segments"].map { |state| item(state, track["effects"], generations[state["generation_id"]]) }
      end
    end

    def items = tracks.flatten
    def missing = items.select { _1.asset.nil? }
    def outdated = items.select(&:outdated)

    # The length of the longest track, estimated without processing anything.
    def duration_ms(gap_ms:)
      tracks.map { |items| items.sum { length_ms(_1) } + gap_ms * (items.size - 1) }.max.to_i
    end

    private

    def item(state, track_effects, generation)
      outdated = generation && [ generation.text, generation.speaker_id ] != state.values_at("text", "speaker_id")
      Item.new(segment_id: state["id"], asset: generation&.asset,
               effects: state["effects"] + track_effects, outdated: outdated || false)
    end

    def length_ms(item)
      return 0 unless item.asset

      item.effects.select { _1["type"] == "speed" }.reduce(item.asset.duration_ms) { |ms, speed| ms / speed["params"]["factor"] }
    end
  end
end
