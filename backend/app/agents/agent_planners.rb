# Entry point to planners, which turn an instruction into steps. A planner only proposes: it
# never touches the project, so a language model can be added here without new permissions.
module AgentPlanners
  ADAPTERS = { "rules" => "AgentPlanners::Rules", "claude" => "AgentPlanners::Claude" }.freeze

  # steps: [{ tool:, arguments: }]. reply: a message for the person, needed when there are no steps.
  Plan = Data.define(:steps, :reply) do
    def initialize(steps: [], reply: nil) = super
  end

  class << self
    attr_writer :current

    def current
      @current ||= ADAPTERS.fetch(ENV.fetch("AGENT_PLANNER", "rules")).constantize.new
    end
  end
end
