module AudioProcessing
  # The effects AudioOS offers and how FFmpeg performs each one. Parameters use the terms an audio
  # editor knows, so the engine can change without touching projects.
  module Effects
    # Bump when an existing effect starts to sound different, so its audio is made again.
    VERSION = 1

    Parameter = Data.define(:default, :range, :step, :unit)
    # `filters` receives the complete parameters, as floats, and returns a list of FFmpeg filters.
    # `targets` says where it can be used. A track's effects run on each of its segments.
    Effect = Data.define(:type, :parameters, :filters, :targets) do
      def initialize(targets: %w[segment track], **) = super
    end

    def self.parameter(default, range, step: 1, unit: nil) = Parameter.new(default:, range:, step:, unit:)

    # Rubber Band changes speed and pitch independently and keeps the character of the voice.
    RUBBER_BAND = "formant=preserved:pitchq=quality"

    ALL = [
      # Comes first, whatever the order in the list, so that a fade ends where the audio ends. See Effects::Normalize.
      Effect.new(
        type: "trim", targets: %w[segment],
        parameters: { "start_s" => parameter(0, 0..3600, step: 0.1, unit: "s"),
                      "length_s" => parameter(0, 0..3600, step: 0.1, unit: "s") }, # A length of 0 means up to the end.
        filters: ->(p) {
          length = ":duration=#{p['length_s']}" if p["length_s"].positive?
          [ "atrim=start=#{p['start_s']}#{length}", "asetpts=PTS-STARTPTS" ]
        }
      ),
      Effect.new(
        type: "gain", parameters: { "db" => parameter(3, -30..20, step: 0.5, unit: "dB") },
        filters: ->(p) { [ "volume=#{p['db']}dB" ] }
      ),
      Effect.new(
        type: "fade", targets: %w[segment], # On a track it would fade every line.
        parameters: { "in_ms" => parameter(200, 0..10_000, step: 50, unit: "ms"),
                      "out_ms" => parameter(200, 0..10_000, step: 50, unit: "ms") },
        filters: ->(p) {
          fade_in, fade_out = p.values_at("in_ms", "out_ms").map { |ms| "afade=t=in:d=#{ms / 1000}" if ms.positive? }
          # The end is found by reversing, because earlier effects may have changed the length.
          [ fade_in, *([ "areverse", fade_out, "areverse" ] if fade_out) ].compact
        }
      ),
      Effect.new(
        type: "speed", parameters: { "factor" => parameter(1.1, 0.5..2.0, step: 0.05, unit: "x") },
        filters: ->(p) { [ "rubberband=tempo=#{p['factor']}:#{RUBBER_BAND}" ] }
      ),
      Effect.new(
        type: "pitch", parameters: { "semitones" => parameter(-2, -12..12, step: 0.5, unit: "st") },
        filters: ->(p) { [ "rubberband=pitch=#{(2**(p['semitones'] / 12)).round(6)}:#{RUBBER_BAND}" ] }
      ),
      Effect.new(
        type: "equalizer",
        parameters: %w[low_db mid_db high_db].index_with { parameter(0, -12..12, step: 0.5, unit: "dB") },
        filters: ->(p) {
          [ "bass=f=120:g=#{p['low_db']}", "equalizer=f=1500:t=o:w=2:g=#{p['mid_db']}", "treble=f=6000:g=#{p['high_db']}" ]
        }
      ),
      Effect.new(
        type: "compressor",
        parameters: { "threshold_db" => parameter(-20, -50..0, unit: "dB"), "ratio" => parameter(3, 1..20, step: 0.5, unit: ":1") },
        filters: ->(p) { [ "acompressor=threshold=#{p['threshold_db']}dB:ratio=#{p['ratio']}:attack=10:release=150" ] }
      ),
      Effect.new(
        type: "noise_reduction", parameters: { "reduction_db" => parameter(12, 1..40, unit: "dB") },
        filters: ->(p) { [ "afftdn=nr=#{p['reduction_db']}:tn=1" ] }
      ),
      # Narrows the sound towards a small speaker: 0 is barely noticeable, 100 is a walkie-talkie.
      Effect.new(
        type: "radio", parameters: { "amount" => parameter(50, 0..100, unit: "%") },
        filters: ->(p) {
          amount = p["amount"] / 100
          [ "highpass=f=#{(100 + 400 * amount).round}", "lowpass=f=#{(9_000 - 6_200 * amount).round}",
            "acompressor=threshold=-24dB:ratio=#{(1 + 7 * amount).round(2)}:makeup=#{(1 + amount).round(2)}" ]
        }
      )
    ].index_by(&:type).freeze

    # How long audio of this length lasts after normalized effects. An estimate, without processing anything.
    def self.duration_ms(duration_ms, effects)
      effects.reduce(duration_ms) do |ms, effect|
        params = effect["params"]
        case effect["type"]
        when "speed" then ms / params["factor"]
        when "trim"
          rest = [ ms - params["start_s"] * 1000, 0 ].max
          params["length_s"].positive? ? [ rest, params["length_s"] * 1000 ].min : rest
        else ms
        end
      end
    end

    # An FFmpeg filter graph that performs normalized effects in order.
    def self.filter_graph(effects)
      effects.flat_map { |effect| ALL.fetch(effect["type"]).filters.call(effect["params"]) }.join(",").presence || "anull"
    end
  end
end
