module Renders
  # Decides what a revision sounds like: which audio, with which effects, on which track and in
  # which order. Mixdown gives this its timing.
  class Arrangement
    Item = Data.define(:segment_id, :asset, :effects, :outdated)

    # A list of tracks, each a list of items. Tracks without segments are left out.
    attr_reader :tracks

    def initialize(revision)
      states = Revisions::Snapshot.read(revision)["tracks"].map { _1["segments"] }.reject(&:empty?)
      generations = Generation.where(id: states.flatten.pluck("generation_id").compact).preload(:asset).index_by(&:id)
      @tracks = states.map do |segments|
        segments.map { |state| item(state, generations[state["generation_id"]]) }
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

    def item(state, generation)
      outdated = generation && [ generation.text, generation.speaker_id ] != state.values_at("text", "speaker_id")
      Item.new(segment_id: state["id"], asset: generation&.asset, effects: state["effects"], outdated: outdated || false)
    end

    def length_ms(item)
      return 0 unless item.asset

      speed = item.effects.find { _1["type"] == "speed" }
      item.asset.duration_ms / (speed ? speed["params"]["factor"] : 1)
    end
  end
end
