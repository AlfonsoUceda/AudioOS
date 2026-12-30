module Speakers
  class Create
    # voices: [{ provider:, voice_id: }]
    def self.call(workspace:, name:, description: nil, voices: [])
      Speaker.transaction do
        speaker = workspace.speakers.create!(name:, description:)
        voices.each { |voice| MapVoice.call(speaker:, provider: voice[:provider], voice_id: voice[:voice_id]) }
        speaker
      end
    end
  end
end
