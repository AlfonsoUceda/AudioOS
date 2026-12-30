module WorkflowOperations
  # What became of a step after it was started or checked.
  #   done:           finished, with its output
  #   waiting:        background work is running; `check` is called again later with the output
  #   failed:         background work failed
  #   needs_approval: nothing was done; `start` is called again once a person approves
  Outcome = Data.define(:status, :output, :code, :message, :kind, :estimate, :scope) do
    def initialize(status:, output: {}, code: nil, message: nil, kind: nil, estimate: {}, scope: {}) = super

    def self.done(**output) = new(status: :done, output:)
    def self.waiting(**output) = new(status: :waiting, output:)
    def self.failed(code, message) = new(status: :failed, code:, message:)
    def self.needs_approval(**details) = new(status: :needs_approval, **details)
  end
end
