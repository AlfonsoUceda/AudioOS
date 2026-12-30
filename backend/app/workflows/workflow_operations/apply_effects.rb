module WorkflowOperations
  class ApplyEffects < Base
    include Selection

    def description = "Add effects to segments, or change the settings of effects they already have. Other effects stay."

    def normalize(params, workspace:)
      allow!(params, "effects", "only")
      effects = Effects::Normalize.call(params["effects"])
      refuse("Choose at least one effect.") if effects.empty?

      { "effects" => effects, "only" => normalize_selection(params["only"], workspace) }
    end
  end
end
