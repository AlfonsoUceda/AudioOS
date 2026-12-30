module Speakers
  # Sets which of a provider's catalogue voices represents a speaker. Only voices the provider
  # already offers are accepted: AudioOS does not clone voices.
  class MapVoice
    def self.call(speaker:, provider:, voice_id:)
      unless AudioProviders.fetch(provider).voice?(voice_id)
        raise DomainError.new("unknown_voice", "Provider '#{provider}' has no voice '#{voice_id}'.")
      end

      voice = speaker.voices.find_or_initialize_by(provider:)
      voice.update!(voice_id:)
      voice
    end
  end
end
