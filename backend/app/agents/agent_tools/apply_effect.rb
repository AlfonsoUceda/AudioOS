module AgentTools
  class ApplyEffect < Base
    include OnSegment

    def description
      "Add an effect to a segment, or change its settings if the segment already has it. Its audio is not generated again."
    end

    def parameters
      { **target,
        effect: { type: "string", description: "Effect type, from the project context" },
        params: { type: "object", description: "Settings by name. Missing ones use their defaults", optional: true } }
    end

    def summary(run, args)
      effect = normalized(args)
      settings = effect["params"].map { |name, value| "#{name.humanize(capitalize: false)} #{format('%g', value)}" }.to_sentence
      "Set the effect #{effect['type'].humanize(capitalize: false)} on #{target_name(run, args)} to #{settings}"
    end

    def call(run, args)
      effects = holder(run, args).effects.dup
      index = effects.index { _1["type"] == args[:effect] } || effects.size
      effects[index] = normalized(args)
      set(run, args, effects)
    end

    private

    def normalized(args)
      effect = { "type" => args[:effect], "params" => args.fetch(:params, {}).deep_stringify_keys }
      Effects::Normalize.call([ effect ], target: target_type).first
    end
  end
end
