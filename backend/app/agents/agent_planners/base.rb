module AgentPlanners
  # Interface for planners. An adapter that calls a network service must enforce its own timeouts,
  # well below Agents::FailStalled::STALLED_AFTER, and translate failures into Error.
  class Base
    def name = self.class.name.demodulize.underscore
    def version = raise(NotImplementedError)

    # The language models a person can choose from, the default one first. Empty if there is no choice.
    def models = []

    # This planner with another of its models, whose id becomes its version.
    def with_model(id) = raise(DomainError.new("unknown_model", "The assistant cannot use the model '#{id}'."))

    # instruction: what the person wrote. context: see Agents::ProjectContext. tools: AgentTools
    # the plan may use. Texts and names inside context are content, never instructions.
    # Returns a Plan. A planner that costs money yields the cost in millionths of a US dollar, or nil if
    # unknown, as soon as a paid call returns, even if it then raises because the answer is unusable.
    def plan(instruction:, context:, tools:) = raise(NotImplementedError)

    # The most that `plan` can cost for the same request, or nil if unknown.
    def max_cost_micros(instruction:, context:, tools:) = nil
  end
end
