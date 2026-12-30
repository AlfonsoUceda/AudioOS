module Agents
  # Fails requests whose worker died while planning.
  class FailStalled
    STALLED_AFTER = 10.minutes

    def self.call
      count = AgentSession.where(status: "planning", created_at: ...STALLED_AFTER.ago).update_all(
        status: "failed", error_code: "stalled", error_message: "Planning did not finish. Ask again.",
        updated_at: Time.current
      )
      Rails.event.notify("audioos.agent_session.stalled", count:) if count.positive?
      count
    end
  end
end
