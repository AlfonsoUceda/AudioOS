module WorkflowOperations
  class RequestApproval < Base
    MAX_LENGTH = 1_000

    def description = "Wait until a person has reviewed the project."
    def needs_approval? = true

    def normalize(params, workspace:)
      allow!(params, "message")
      message = params["message"].is_a?(String) ? params["message"].delete("\u0000").strip : ""
      refuse("Say what to review, in at most #{MAX_LENGTH} characters.") unless message.length.between?(1, MAX_LENGTH)

      { "message" => message }
    end

    def start(step, approval: nil)
      return Outcome.done(approval_id: approval.id) if approval

      Outcome.needs_approval(kind: "review", message: step.params["message"])
    end

    # The person reviewed one revision. Anything newer, new audio included, was not reviewed.
    def covered?(step, approval) = step.workflow_run.project.head_revision_number == approval.revision_number
  end
end
