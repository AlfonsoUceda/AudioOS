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
  end
end
