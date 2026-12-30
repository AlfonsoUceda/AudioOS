module AgentTools
  class RemoveTrack < Base
    def description = "Remove a track and all its segments. Restoring an earlier revision brings them back."
    def parameters = { track_id: { type: "string", description: "Track ID" } }
    def summary(run, args) = "Remove the track #{run.track(args[:track_id]).name} and its segments"
    def call(run, args) = Tracks::Discard.call(track: run.track(args[:track_id]), author: run.author)
  end
end
