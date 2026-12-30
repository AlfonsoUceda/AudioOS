module AgentTools
  class ApplyTrackEffect < ApplyEffect
    include OnTrack

    def description
      "Add an effect to a whole track, or change its settings if the track already has it. " \
        "Every segment of the track gets it after its own effects, also segments added later."
    end
  end
end
