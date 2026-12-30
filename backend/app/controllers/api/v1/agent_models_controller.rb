module Api
  module V1
    class AgentModelsController < BaseController
      # The language models the agent can use, the default one first. Empty if there is no choice.
      def index = render_data(AgentPlanners.current.models.map(&:to_h))
    end
  end
end
