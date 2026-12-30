module Effects
  # Checks a list of effects sent by a client and fills in defaults, so stored effects are
  # complete and equal lists compare as equal.
  class Normalize
    MAX_EFFECTS = 10

    def self.call(effects)
      refuse("Effects must be a list.") unless effects.is_a?(Array)
      refuse("A segment can have at most #{MAX_EFFECTS} effects.") if effects.size > MAX_EFFECTS

      effects.map { |effect| normalize(effect) }
    end

    def self.normalize(effect)
      unless effect.is_a?(Hash) && (effect.keys - %w[type params]).empty?
        refuse("Each effect needs a type and, optionally, params.")
      end
      definition = AudioProcessing::Effects::ALL[effect["type"]] ||
        refuse("Unknown effect '#{effect['type'].to_s.truncate(50)}'.")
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
