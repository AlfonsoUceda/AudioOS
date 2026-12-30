module AgentTools
  class ChangeSpeakerVoice < Base
    def description
      "Set which of a provider's catalogue voices represents a speaker, in every project of the workspace. " \
        "Existing audio keeps the old voice."
    end

    def parameters
      { speaker_id: { type: "string", description: "Speaker ID" },
        provider: { type: "string", description: "Provider name" },
        voice_id: { type: "string", description: "One of the provider's voice IDs" } }
    end

    def summary(run, args) = "Use the voice #{args[:voice_id]} for #{run.speaker(args[:speaker_id]).name}"

    def warning(_run, _args)
      "This applies to every project in the workspace, and restoring a revision does not undo it. " \
        "Existing audio keeps the old voice until it is generated again."
    end

    def call(run, args)
      Speakers::MapVoice.call(speaker: run.speaker(args[:speaker_id]), **args.slice(:provider, :voice_id))
    end
  end
end
