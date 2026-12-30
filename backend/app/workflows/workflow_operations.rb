# The operations a workflow step can perform. Each one is built on existing domain operations.
module WorkflowOperations
  def self.all
    @all ||= [ ApplyEffects, GenerateSpeech, RequestApproval, Export ].map(&:new)
  end

  def self.fetch(name)
    all.find { _1.name == name } ||
      raise(DomainError.new("invalid_workflow", "Unknown operation '#{name.to_s.truncate(50)}'."))
  end
end
