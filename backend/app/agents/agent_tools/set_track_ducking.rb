module AgentTools
  class SetTrackDucking < Base
    def description
      "Lower a track, such as music, while other tracks sound, and bring it back in between. Tracks that are lowered do not lower others."
    end

    def parameters
      { track_id: { type: "string", description: "Track ID" },
        duck_db: { type: "integer", description: "Decibels to lower it by, from 0 (never) to 40. 12 suits music under a voice" } }
    end

    def summary(run, args)
      name = run.track(args[:track_id]).name
      args[:duck_db].zero? ? "Stop lowering the track #{name} under others" : "Lower the track #{name} by #{args[:duck_db]} dB while others sound"
    end

    def call(run, args)
      Tracks::Update.call(track: run.track(args[:track_id]), author: run.author, attributes: args.slice(:duck_db))
    end
  end
end
