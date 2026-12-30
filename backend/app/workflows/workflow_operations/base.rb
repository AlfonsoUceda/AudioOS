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

    # Performs the step on the run's project and returns an Outcome. Runs in a transaction that
    # holds the project's lock, so it must only touch the database and queue jobs. A DomainError
    # fails the step for good. `approval` is set only right after a person approved this step.
    def start(step, approval: nil) = raise(NotImplementedError)

    # Looks at the background work of a step that is waiting.
    def check(step) = raise(NotImplementedError)

    # Whether what the person approved is still what the step would do.
    def covered?(step, approval) = raise(NotImplementedError)

    private

    def allow!(params, *names)
      unknown = params.keys - names
      refuse("'#{name}' has no parameter '#{unknown.first.truncate(50)}'.") if unknown.any?
    end

    def refuse(message) = raise(DomainError.new("invalid_workflow", message))
  end
end
