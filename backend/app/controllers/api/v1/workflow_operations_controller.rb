module Api
  module V1
    class WorkflowOperationsController < BaseController
      def index
        render_data({
          operations: WorkflowOperations.all.map { Presenter.workflow_operation(_1) },
          facts: WorkflowFacts::ALL.map { |name, description| { name:, description: } }
        })
      end
    end
  end
end
