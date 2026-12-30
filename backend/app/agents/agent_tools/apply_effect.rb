module AgentTools
  class ApplyEffect < Base
    def description
      "Add an effect to a segment, or change its settings if the segment already has it. Its audio is not generated again."
    end

    def parameters
      { segment_id: { type: "string", description: "Segment ID" },
        effect: { type: "string", description: "Effect type, from the project context" },
        params: { type: "object", description: "Settings by name. Missing ones use their defaults", optional: true } }
    end

    def summary(run, args)
      effect = normalized(args)
      settings = effect["params"].map { |name, value| "#{name.humanize(capitalize: false)} #{format('%g', value)}" }.to_sentence
      "Set the effect #{effect['type'].humanize(capitalize: false)} on #{run.label(args[:segment_id])} to #{settings}"
    end

    def call(run, args)
      segment = run.segment(args[:segment_id])
      effects = segment.effects.dup
      index = effects.index { _1["type"] == args[:effect] } || effects.size
      effects[index] = normalized(args)
      Segments::SetEffects.call(segment:, author: run.author, effects:)
    end

    private

    def normalized(args)
      Effects::Normalize.call([ { "type" => args[:effect], "params" => args.fetch(:params, {}).deep_stringify_keys } ]).first
    end
  end
end
