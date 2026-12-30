module AudioProviders
  # Offline provider for development and tests. It renders one tone per word as a valid WAV file.
  # The output is deterministic, but it is not speech.
  class Mock < Base
    SAMPLE_RATE = 24_000
    PITCHES = { "mock-alto" => 220.0, "mock-tenor" => 147.0, "mock-bass" => 98.0 }.freeze

    def models
      [ ModelSpec.new(id: "mock-tts-1", operations: [ :text_to_speech ], max_characters: 5_000,
                      options: { "speed" => { default: 1.0, range: 0.5..2.0 } }) ]
    end

    def voices = PITCHES.keys.map { |id| Voice.new(id:, name: id.delete_prefix("mock-").capitalize) }

    def max_cost_micros(text:, model:) = 0

    def generate_speech(text:, voice_id:, model:, options:)
      samples = text.split.flat_map { |word| word_samples(word, PITCHES.fetch(voice_id), options.fetch("speed")) }
      Speech.new(audio: wav(samples), mime_type: "audio/wav", extension: "wav", request_id: "mock-#{SecureRandom.uuid}",
                 model_version: "1", cost_micros: 0, cost_currency: "USD",
                 licensing: { "terms" => "Synthetic test tones. No usage restrictions." })
    end

    private

    def word_samples(word, pitch, speed)
      frequency = pitch * (1 + (word.sum % 12) / 24.0)
      length = (SAMPLE_RATE * (0.12 + 0.04 * [ word.length, 12 ].min) / speed).round
      tone = Array.new(length) do |i|
        envelope = Math.sin(Math::PI * i / length)
        (Math.sin(2 * Math::PI * frequency * i / SAMPLE_RATE) * envelope * 9_000).round
      end
      tone + Array.new((SAMPLE_RATE * 0.06 / speed).round, 0)
    end

    def wav(samples)
      data = samples.pack("s<*")
      [ "RIFF", 36 + data.bytesize, "WAVE", "fmt ", 16, 1, 1, SAMPLE_RATE, SAMPLE_RATE * 2, 2, 16,
        "data", data.bytesize ].pack("a4Va4a4VvvVVvva4V") + data
    end
  end
end
