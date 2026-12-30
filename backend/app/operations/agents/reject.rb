module Agents
  class Reject
    def self.call(session:, reviewer:)
      session.with_lock do
        Decision.ensure_open!(session)
        session.update!(status: "rejected", decided_by: reviewer, decided_at: Time.current)
      end
      Rails.event.notify("audioos.agent_session.rejected", agent_session_id: session.id)
      session
    end
  end
end
