module Agents
  # A plan is decided once.
  module Decision
    def self.ensure_open!(session)
      return if session.awaiting_approval?

      raise DomainError.new("not_awaiting_approval", "This request is not waiting for approval.", status: :conflict)
    end
  end
end
