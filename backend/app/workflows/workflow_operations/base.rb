module WorkflowOperations
  # Interface for operations. A step's params are data written by a client, so `normalize`
  # accepts only what the operation knows.
  class Base
    def name = self.class.name.demodulize.underscore
    def description = raise(NotImplementedError)

    # Whether the step waits for a person before it goes on.
    def needs_approval? = false

    # Whether a failure may be repeated without asking. Never true for something that costs money.
    def repeatable? = false

    # Returns complete params with string keys, or raises DomainError.
    def normalize(params, workspace:) = raise(NotImplementedError)

    private

    def allow!(params, *names)
      unknown = params.keys - names
      refuse("'#{name}' has no parameter '#{unknown.first.truncate(50)}'.") if unknown.any?
    end

    def refuse(message) = raise(DomainError.new("invalid_workflow", message))
  end
end
