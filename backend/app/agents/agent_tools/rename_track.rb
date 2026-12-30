module AgentTools
  class RenameTrack < Base
    def description = "Rename a track."

    def parameters
      { track_id: { type: "string", description: "Track ID" }, name: { type: "string", description: "New name" } }
    end

    def summary(run, args) = "Rename the track #{run.track(args[:track_id]).name} to #{args[:name]}"
    def call(run, args) = Tracks::Update.call(track: run.track(args[:track_id]), author: run.author, attributes: args.slice(:name))
  end
end
