module AgentPlanners
  # A planner could not answer. `message` is shown to the person.
  class Error < StandardError
    attr_reader :code

    def initialize(message, code: "planner_failed")
      @code = code
      super(message)
    end
  end
end
