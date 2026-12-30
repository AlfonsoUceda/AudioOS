module WorkflowOperations
  class GenerateSpeech < Base
    include Selection

    def description
      "Generate audio for segments that have none, or whose text or speaker changed. A person approves the amount first."
    end

    def needs_approval? = true

    def normalize(params, workspace:)
      allow!(params, "provider", "model", "options", "only")
      { "provider" => provider(params["provider"]), "model" => model(params["provider"], params["model"]),
        "options" => options(params.fetch("options", {})), "only" => normalize_selection(params["only"], workspace) }
    end

    private

    def provider(name) = name && AudioProviders.fetch(name) && name

    def model(provider, id)
      return if id.nil?

      adapters = provider ? [ AudioProviders.fetch(provider) ] : AudioProviders.registry.each.map(&:last)
      adapters.any? { _1.model?(id) } ? id : refuse("Unknown model '#{id.to_s.truncate(50)}'.")
    end

    # Which options exist depends on the provider, so the rest is checked when the step runs.
    def options(value)
      return value if value.is_a?(Hash) && value.all? { |key, setting| key.match?(/\A\w{1,50}\z/) && setting.is_a?(Numeric) }

      refuse("'options' must be names with numbers.")
    end
  end
end
