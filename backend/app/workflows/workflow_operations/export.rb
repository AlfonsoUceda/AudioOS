module WorkflowOperations
  class Export < Base
    def description = "Export the project as one audio file. Every segment needs up-to-date audio."
    def repeatable? = true

    def normalize(params, workspace:)
      allow!(params, *Renders::Settings::DEFAULTS.keys.map(&:to_s))
      Renders::Settings.call(params).stringify_keys
    end
  end
end
