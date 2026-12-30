module AgentTools
  class RemoveEffect < Base
    include OnSegment

    def description = "Take one effect off a segment."

    def parameters
      { **target, effect: { type: "string", description: "Effect type" } }
    end

    def summary(run, args) = "Take the effect #{args[:effect].humanize(capitalize: false)} off #{target_name(run, args)}"

    def call(run, args)
      set(run, args, holder(run, args).effects.reject { _1["type"] == args[:effect] })
    end
  end
end
