module Effects
  # Checks a list of effects sent by a client and fills in defaults, so stored effects are
  # complete and equal lists compare as equal.
  class Normalize
    def self.call(effects, target: "segment")
      refuse("Effects must be a list.") unless effects.is_a?(Array)

      normalized = effects.map { |effect| normalize(effect, target) }
      # Also keeps repeated slow-downs from multiplying the length of the audio.
      repeated = normalized.pluck("type").tally.find { |_, count| count > 1 }&.first
      refuse("Effect '#{repeated}' can be used only once per #{target}.") if repeated
      # Trimming later would cut off a fade, or keep a different part after a change of speed.
      normalized.partition { _1["type"] == "trim" }.flatten(1)
    end

    def self.normalize(effect, target)
      unless effect.is_a?(Hash) && (effect.keys - %w[type params]).empty?
        refuse("Each effect needs a type and, optionally, params.")
      end
      definition = AudioProcessing::Effects::ALL[effect["type"]] ||
        refuse("Unknown effect '#{effect['type'].to_s.truncate(50)}'.")
      refuse("Effect '#{definition.type}' cannot be used on a #{target}.") unless definition.targets.include?(target)
      params = effect.fetch("params", {})
      refuse("The params of '#{definition.type}' must be an object.") unless params.is_a?(Hash)
      unknown = params.keys - definition.parameters.keys
      refuse("Effect '#{definition.type}' has no '#{unknown.first.truncate(50)}'.") if unknown.any?

      { "type" => definition.type, "params" => definition.parameters.to_h { |name, rule|
        [ name, number(params.fetch(name, rule.default), rule, "#{definition.type}.#{name}") ]
      } }
    end

    def self.number(value, rule, label)
      return value.to_f if value.is_a?(Numeric) && rule.range.cover?(value)

      refuse("'#{label}' must be a number from #{rule.range.min} to #{rule.range.max}.")
    end

    def self.refuse(message) = raise(DomainError.new("invalid_effects", message))
    private_class_method :normalize, :number, :refuse
  end
end
