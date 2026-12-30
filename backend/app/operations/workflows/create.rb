module Workflows
  class Create
    def self.call(workspace:, author:, name:, steps:, description: nil)
      steps = Definition.call(steps, workspace:)
      Workflow.create!(workspace:, created_by: author, name:, description:, steps:)
    end
  end
end
