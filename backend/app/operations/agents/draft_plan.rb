module Agents
  # Asks the planner for steps, previews them, and leaves the result waiting for approval.
  # Nothing in the project changes here, and no transaction is open while the planner works.
  class DraftPlan
    MAX_STEPS = 100

    def self.call(session_id) = new(AgentSession.find(session_id)).call

    def initialize(session)
      @session = session
    end

    def call
      return unless session.planning?

      context = read_context
      plan = ask_planner(context)
      finish(base_revision_number: context[:project][:revision], reply: plan.reply, **outcome(plan, context))
    rescue AgentPlanners::Error, DomainError => error
      fail_with(error.code, error.message)
    rescue ActiveRecord::RecordNotFound
      fail_with("invalid_plan", "The plan refers to something that is not in this project.")
    rescue ActiveRecord::RecordInvalid => error
      fail_with("invalid_plan", error.record.errors.full_messages.to_sentence)
    rescue StandardError => error
      fail_with("internal_error", "Planning failed unexpectedly.")
      raise error
    end

    private

    attr_reader :session

    # Locked, so that the content and the revision number belong together.
    def read_context
      project = session.project
      project.with_lock { ProjectContext.of(project, focus_segment_id: session.focus_segment_id) }
    end

    def ask_planner(context)
      planner = chosen_planner
      request = { instruction: session.instruction, context:, tools: AgentTools.all }
      reserve(planner.max_cost_micros(**request))
      planner.plan(**request) { |cost_micros| Usage::Record.plan(session:, planner:, cost_micros:) }
    end

    # The server may have been restarted with another planner since the person asked.
    def chosen_planner
      planner = AgentPlanners.current
      session.planner == planner.name && planner.models.any? ? planner.with_model(session.planner_version) : planner
    end

    # Refuses to start what the workspace's spending limit does not leave room for.
    def reserve(max_cost_micros)
      AgentSession.transaction do
        Usage::Limit.check!(workspace_id: session.project.workspace_id, costs: [ max_cost_micros ])
        session.update!(max_cost_micros:)
      end
    end

    def outcome(plan, context)
      return { status: "answered" } if plan.steps.empty?
      raise DomainError.new("plan_too_large", "The plan has more than #{MAX_STEPS} steps.") if plan.steps.size > MAX_STEPS

      preview = Run.preview(session:, author: session.requested_by, steps: plan.steps)
      read_only = plan.steps.all? { AgentTools.fetch(_1[:tool]).read_only? }
      { status: read_only ? "answered" : "awaiting_approval", steps: preview.steps, changes_preview: preview.changes,
        estimate: preview.estimate }
    end

    def fail_with(code, message) = finish(status: "failed", error_code: code, error_message: message)

    def finish(**attributes)
      session.with_lock { session.update!(attributes) if session.planning? }
      Rails.event.notify("audioos.agent_session.#{session.status}", agent_session_id: session.id,
                         planner: session.planner, steps: session.steps.size, error_code: session.error_code)
    end
  end
end
