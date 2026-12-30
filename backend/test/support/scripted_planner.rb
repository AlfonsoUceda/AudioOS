# Proposes whatever the block returns: an array of [tool, arguments] steps, or a Plan.
class ScriptedPlanner < AgentPlanners::Base
  attr_reader :context

  def initialize(&script) = @script = script
  def version = "test"
  def max_cost_micros(**) = 0

  def plan(context:, **)
    @context = context
    result = @script.call(context)
    return result if result.is_a?(AgentPlanners::Plan)

    AgentPlanners::Plan.new(steps: result.map { |tool, arguments| { tool:, arguments: } })
  end

  def self.install(&) = new(&).tap { AgentPlanners.current = _1 }
end
