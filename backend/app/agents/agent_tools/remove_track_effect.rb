module AgentTools
  class RemoveTrackEffect < RemoveEffect
    include OnTrack

    def description = "Take one effect off a whole track. The effects of its segments stay."
  end
end
