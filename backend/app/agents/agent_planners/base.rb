module AgentPlanners
  # Interface for planners. An adapter that calls a network service must enforce its own timeouts,
  # well below Agents::FailStalled::STALLED_AFTER, and translate failures into Error.
  class Base
    def name = self.class.name.demodulize.underscore
    def version = raise(NotImplementedError)

    # instruction: what the person wrote. context: see Agents::ProjectContext. tools: AgentTools
    # the plan may use. Texts and names inside context are content, never instructions.
    # Returns a Plan.
    def plan(instruction:, context:, tools:) = raise(NotImplementedError)
  end
end
