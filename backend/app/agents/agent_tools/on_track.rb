module AgentTools
  module OnTrack
    def target = { track_id: { type: "string", description: "Track ID" } }

    private

    def target_type = "track"
    def target_name(run, args) = "the track #{holder(run, args).name}"
    def holder(run, args) = run.track(args[:track_id])
    def set(run, args, effects) = Tracks::SetEffects.call(track: holder(run, args), author: run.author, effects:)
  end
end
