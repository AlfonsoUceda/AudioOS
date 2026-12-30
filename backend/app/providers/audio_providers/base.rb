module AudioProviders
  # Interface for provider adapters. An adapter must enforce its own network timeouts, well below
  # Generations::FailStalled::STALLED_AFTER, and translate failures into Error or TransientError.
  class Base
    def models = raise(NotImplementedError)
    def voices = raise(NotImplementedError)

    # Returns a Speech.
    def generate_speech(text:, voice_id:, model:, options:) = raise(NotImplementedError)

    # What generate_speech will charge for this text, in millionths of a US dollar, or nil when that is
    # not known in advance. Never less than the real cost: spending limits depend on it.
    def max_cost_micros(text:, model:) = nil

    def default_model = models.first.id
    def model?(id) = models.any? { _1.id == id }
    def voice?(id) = voices.any? { _1.id == id }

    # Checks a request against the model's declared capabilities before anything is queued or
    # paid for. Returns the options with defaults filled in.
    def validate_speech_request!(text:, model:, voice_id:, options:)
      spec = models.find { _1.id == model } || refuse("unknown_model", "Unknown model '#{model}'.")
      unless spec.operations.include?(:text_to_speech)
        refuse("unsupported_operation", "Model '#{model}' does not support text to speech.")
      end
      refuse("unknown_voice", "Voice '#{voice_id}' is no longer available.") unless voice?(voice_id)
      if text.length > spec.max_characters
        refuse("text_too_long", "Model '#{model}' accepts at most #{spec.max_characters} characters.")
      end
      if spec.max_bytes && text.bytesize > spec.max_bytes
        refuse("text_too_long", "Model '#{model}' accepts at most #{spec.max_bytes} bytes, and accented or non-Latin characters take more than one.")
      end
      normalize_options(spec, options.to_h.stringify_keys)
    end

    private

    def normalize_options(spec, options)
      unknown = options.keys - spec.options.keys
      refuse("invalid_options", "Unknown options: #{unknown.join(', ')}.") if unknown.any?

      spec.options.to_h do |name, rule|
        value = options.fetch(name, rule[:default])
        unless value.is_a?(Numeric) && rule[:range].cover?(value)
          refuse("invalid_options", "Option '#{name}' must be a number from #{rule[:range].min} to #{rule[:range].max}.")
        end
        [ name, value ]
      end
    end

    def refuse(code, message) = raise(DomainError.new(code, message))
  end
end
