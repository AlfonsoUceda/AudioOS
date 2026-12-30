module Agents
  # Accepts an instruction and queues its planning.
  class Request
    def self.call(project:, requester:, instruction:, focus_segment_id: nil, correlation_id: nil)
      if focus_segment_id && !project.tracks.joins(:segments).exists?(segments: { id: focus_segment_id })
        raise DomainError.new("segment_not_found", "The segment does not exist in this project.")
      end

      planner = AgentPlanners.current
      AgentSession.transaction do
        AgentSession.create!(project:, requested_by: requester, instruction:, focus_segment_id:, correlation_id:,
                             planner: planner.name, planner_version: planner.version)
                    .tap { DraftPlanJob.perform_later(_1.id) }
      end
    end
  end
end
