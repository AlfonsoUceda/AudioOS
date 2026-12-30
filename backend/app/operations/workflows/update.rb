module Workflows
  class Update
    # attributes: any of name, description and steps.
    def self.call(workflow:, attributes:)
      attributes = attributes.to_h.symbolize_keys.slice(:name, :description, :steps)
      attributes[:steps] = Definition.call(attributes[:steps], workspace: workflow.workspace) if attributes.key?(:steps)

      workflow.with_lock do
        workflow.assign_attributes(attributes)
        workflow.version += 1 if workflow.steps_changed?
        workflow.save!
      end
      workflow
    end
  end
end
