module AgentTools
  # Interface for tools. Arguments come from a planner, possibly a language model, so they are
  # untrusted: they are checked here, and records are only looked up through the Run's project.
  class Base
    TYPES = { "string" => String, "integer" => Integer, "number" => Numeric, "object" => Hash }.freeze

    def name = self.class.name.demodulize.underscore
    def description = raise(NotImplementedError)

    # { argument name => { type:, description:, optional: } }
    def parameters = raise(NotImplementedError)

    # Read-only tools answer a question and need no approval.
    def read_only? = false

    # Whether the tool must be the only step of its plan.
    def alone? = read_only?

    # What the step does, for the person who approves it. Written here, never by the planner.
    def summary(run, args) = raise(NotImplementedError)

    # A consequence that is easy to miss, or nil.
    def warning(run, args) = nil

    def call(run, args) = raise(NotImplementedError)

    # The JSON Schema a language model needs to call the tool.
    def input_schema
      { type: "object", additionalProperties: false, required: required.map(&:to_s),
        properties: parameters.transform_values { _1.slice(:type, :description) } }
    end

    # Returns the arguments with symbol keys.
    def validate!(args)
      args = args.to_h.symbolize_keys
      valid = (args.keys - parameters.keys).empty? && (required - args.keys).empty? &&
        args.all? { |key, value| value.is_a?(TYPES.fetch(parameters[key][:type])) }
      raise DomainError.new("invalid_plan", "The plan calls '#{name}' with invalid arguments.") unless valid

      args
    end

    private

    def required = parameters.reject { |_, rule| rule[:optional] }.keys
  end
end
