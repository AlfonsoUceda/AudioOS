module Workflows
  # Checks a list of steps sent by a client and completes it, so a stored workflow can always be
  # read the same way.
  class Definition
    MAX_STEPS = 30
    MAX_RETRIES = 3
    KEYS = %w[operation params condition on_failure retries].freeze
    ON_FAILURE = %w[stop continue].freeze
    COMPARISONS = %w[more_than at_most].freeze

    def self.call(...) = new(...).call

    def initialize(steps, workspace:)
      @steps = steps
      @workspace = workspace
    end

    def call
      unless @steps.is_a?(Array) && @steps.size.between?(1, MAX_STEPS)
        refuse("A workflow needs a list of 1 to #{MAX_STEPS} steps.")
      end

      @steps.each.with_index(1).map do |step, number|
        normalize(step)
      rescue DomainError => error
        refuse("Step #{number}: #{error.message}")
      end
    end

    private

    def normalize(step)
      unless step.is_a?(Hash) && (step.keys - KEYS).empty?
        refuse("a step accepts #{KEYS.to_sentence}.")
      end
      params = step["params"] || {}
      refuse("'params' must be an object.") unless params.is_a?(Hash)

      operation = WorkflowOperations.fetch(step["operation"])
      { "operation" => operation.name, "params" => operation.normalize(params, workspace: @workspace),
        "condition" => condition(step["condition"]), "on_failure" => on_failure(step["on_failure"]),
        "retries" => retries(step["retries"] || 0, operation) }
    end

    def condition(value)
      return if value.nil?

      valid = value.is_a?(Hash) && value.keys.sort == %w[fact is value] && WorkflowFacts::ALL.key?(value["fact"]) &&
        COMPARISONS.include?(value["is"]) && value["value"].is_a?(Integer) && value["value"].between?(0, 1_000_000_000)
      return value.slice("fact", "is", "value") if valid

      refuse("a condition needs a fact (#{WorkflowFacts::ALL.keys.join(', ')}), " \
             "'is' (#{COMPARISONS.join(' or ')}) and a whole number as value.")
    end

    def on_failure(value)
      return value || "stop" if value.nil? || ON_FAILURE.include?(value)

      refuse("'on_failure' must be #{ON_FAILURE.join(' or ')}.")
    end

    def retries(value, operation)
      unless value.is_a?(Integer) && value.between?(0, MAX_RETRIES)
        refuse("'retries' must be a whole number from 0 to #{MAX_RETRIES}.")
      end
      return value if value.zero? || operation.repeatable?

      refuse("'#{operation.name}' cannot be retried automatically.")
    end

    def refuse(message) = raise(DomainError.new("invalid_workflow", message))
  end
end
