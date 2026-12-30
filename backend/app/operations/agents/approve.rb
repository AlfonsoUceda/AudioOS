module Agents
  # Applies an approved plan. Refuses if the project's content changed after the plan was made,
  # because the person approved a preview of different content. New audio alone does not count.
  class Approve
    def self.call(session:, approver:)
      AgentSession.transaction do
        session.lock!
        Decision.ensure_open!(session)
        project = session.project.lock!
        revisions = project.revisions.where(number: [ session.base_revision_number, project.head_revision_number ])

        if Revisions::Compare.same_content?(*revisions.minmax_by(&:number))
          outcome = Run.apply(session:, author: approver, steps: session.steps)
          if Usage::Price.risen?(session.estimate, outcome.estimate[:cost_micros])
            raise DomainError.new("price_increased", "This now costs more than the plan said. Ask again to see the new price.",
                                  status: :conflict)
          end
          session.update!(status: "applied", decided_by: approver, decided_at: Time.current, steps: outcome.steps,
                          changes_preview: outcome.changes, estimate: outcome.estimate,
                          result_revision_number: outcome.revision_number, generation_ids: outcome.generation_ids)
        else
          session.update!(status: "outdated")
        end
      end
      Rails.event.notify("audioos.agent_session.#{session.status}", agent_session_id: session.id,
                         revision: session.result_revision_number, generations: session.generation_ids.size)
      return session if session.applied?

      raise DomainError.new("plan_outdated", "The project changed after this plan was made. Ask again to get a new one.",
                            status: :conflict)
    end
  end
end
