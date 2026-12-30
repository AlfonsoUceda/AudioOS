module AgentPlanners
  # Offline planner. It understands a fixed set of English sentences, so it needs no credentials
  # and always answers the same way. It is not a language model: it never guesses, and when any
  # part of an instruction is unclear it plans nothing and says so.
  class Rules < Base
    def version = "1"
    def max_cost_micros(**) = 0
    def plan(instruction:, context:, tools:) = Interpreter.new(context).plan(instruction)
  end
end
