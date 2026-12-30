# A second offline provider with its own voices, model, limit and price, and no options.
class OtherProvider < AudioProviders::Mock
  VOICES = { "other-1" => "mock-tenor", "other-2" => "mock-bass" }.freeze

  def models
    [ AudioProviders::ModelSpec.new(id: "other-tts", operations: [ :text_to_speech ], max_characters: 100, options: {}) ]
  end

  def voices = VOICES.keys.map { AudioProviders::Voice.new(id: _1, name: _1) }

  def max_cost_micros(text:, model:) = text.length * 30

  def generate_speech(text:, voice_id:, model:, **)
    super(text:, voice_id: VOICES.fetch(voice_id), model: "mock-tts-1", options: { "speed" => 1.0 })
      .with(cost_micros: max_cost_micros(text:, model:), cost_currency: "USD")
  end

  # Enables both providers, the mock first.
  def self.install
    AudioProviders.registry = AudioProviders::Registry.new("mock" => AudioProviders::Mock.new, "other" => new)
  end
end
