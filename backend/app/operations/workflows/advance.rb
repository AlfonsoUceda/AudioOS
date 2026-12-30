module Workflows
  # Moves a run forward as far as it can go now: until a step waits for background work or for a
  # person, or the run ends. Everything a call does is one transaction, so a crash repeats nothing
  # and loses nothing. Extra calls do no harm: `wake_at` lets only one of them through.
  class Advance
    WAIT = 2..30
    # Forgives small differences between clocks. Must stay below the shortest wait.
    EARLY = 1.second

    # approval: the one a person has just given for the current step.
    def self.call(run_id, approval: nil)
      WorkflowRun.transaction do
        run = WorkflowRun.lock.find(run_id)
        new(run, approval).call if run.running? && run.wake_at <= EARLY.from_now
      end
    end

    def initialize(run, approval)
      @run = run
      @approval = approval
    end

    def call
      run.project.lock!
      run.steps.select(&:unfinished?).each do |step|
        outcome = perform(step)
        @approval = nil
        return unless settle(step, outcome)
      end
      finish("succeeded")
    end

    private

    attr_reader :run, :approval

    # A step that fails half-way leaves nothing behind but its failure.
    def perform(step)
      operation = WorkflowOperations.fetch(step.operation)
      WorkflowRun.transaction(requires_new: true) do
        run.project.reload # Earlier steps may have changed it through another instance.
        next operation.check(step) if step.running?
        next :skip if step.pending? && !WorkflowFacts.met?(step.condition, run.project)

        step.attempts += 1 if step.pending?
        step.started_at = Time.current
        operation.start(step, approval:)
      end
    rescue DomainError => error
      refuse(error.code, error.message)
    rescue ActiveRecord::RecordInvalid => error
      refuse("validation_failed", error.record.errors.full_messages.to_sentence)
    rescue StandardError => error
      Rails.error.report(error, context: { workflow_run_id: run.id, step: step.position })
      Rails.logger.error(error.full_message(highlight: false))
      WorkflowOperations::Outcome.failed("internal_error", "The step failed unexpectedly.")
    end

    # Repeating a request that the domain refused would only be refused again.
    def refuse(code, message)
      @refused = true
      WorkflowOperations::Outcome.failed(code, message)
    end

    # Records the outcome. Returns whether to go on with the next step now.
    def settle(step, outcome)
      refused, @refused = @refused, false
      return close(step, "skipped") if outcome == :skip

      case outcome.status
      when :done then close(step, "succeeded", output: outcome.output)
      when :waiting then wait_for(step, outcome.output)
      when :needs_approval then ask(step, outcome)
      when :failed then refused || !repeat?(step) ? give_up(step, outcome) : repeat(step, outcome)
      end
    end

    def close(step, status, **attributes)
      step.update!(status:, finished_at: Time.current, error_code: nil, error_message: nil, **attributes)
      notify_step(step)
      true
    end

    def wait_for(step, output)
      step.update!(status: "running", output:)
      # Look often at first, then less and less.
      wake(((Time.current - step.started_at) / 4).clamp(WAIT).seconds)
    end

    def ask(step, outcome)
      step.update!(status: "awaiting_approval")
      step.approvals.create!(workspace_id: run.workspace_id, project_id: run.project_id, kind: outcome.kind,
                             message: outcome.message, estimate: outcome.estimate, scope: outcome.scope,
                             revision_number: run.project.head_revision_number)
      run.update!(status: "awaiting_approval", wake_at: nil)
      notify("awaiting_approval")
      false
    end

    def repeat?(step) = step.attempts <= step.retries && WorkflowOperations.fetch(step.operation).repeatable?

    def repeat(step, outcome)
      step.update!(status: "pending", error_code: outcome.code, error_message: outcome.message)
      wake((10 * 3**(step.attempts - 1)).seconds)
    end

    def give_up(step, outcome)
      close(step, "failed", error_code: outcome.code, error_message: outcome.message)
      return true if step.on_failure == "continue"

      finish("failed")
      false
    end

    def wake(delay)
      run.update!(wake_at: delay.from_now)
      AdvanceJob.set(wait_until: run.wake_at).perform_later(run.id)
      false
    end

    def finish(status)
      run.update!(status:, wake_at: nil, finished_at: Time.current)
      notify(status)
    end

    def notify(event)
      Webhooks::Publish.workflow_run(run)
      Rails.event.notify("audioos.workflow_run.#{event}", workflow_run_id: run.id)
    end

    def notify_step(step)
      Rails.event.notify("audioos.workflow_step.#{step.status}", workflow_run_id: run.id, position: step.position,
                         operation: step.operation, attempts: step.attempts, error_code: step.error_code)
    end
  end
end
