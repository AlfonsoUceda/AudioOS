module VoicePreviews
  # Runs one queued preview. A failure is not repeated by itself: the person can ask again.
  class Execute
    def self.call(preview_id)
      preview = VoicePreview.claim(preview_id)
      new(preview).call if preview
    end

    def initialize(preview)
      @preview = preview
    end

    def call
      provider = AudioProviders.fetch(preview.provider)
      options = provider.validate_speech_request!(text: preview.text, model: preview.model, voice_id: preview.voice_id, options: {})
      speech = provider.generate_speech(text: preview.text, voice_id: preview.voice_id, model: preview.model, options:)
      Usage::Record.preview(preview:, speech:)
      store(speech)
    rescue AudioProviders::Error, DomainError => error
      fail_with(error.code, error.message)
    rescue AudioProcessing::InvalidAudio => error
      fail_with("invalid_audio", error.message)
    rescue StandardError => error
      fail_with("internal_error", "The preview failed unexpectedly.")
      raise error
    end

    private

    attr_reader :preview

    def store(speech)
      Tempfile.create([ "preview", ".#{speech.extension}" ], binmode: true) do |file|
        file.write(speech.audio)
        file.flush
        recorded = Assets::Store.call(path: file.path, filename: "#{preview.id}.#{speech.extension}", mime_type: speech.mime_type) do |upload|
          preview.while_owned do
            asset = upload.record!(workspace_id: preview.workspace_id, kind: "voice_preview", provenance: provenance(speech), licensing: speech.licensing)
            preview.update!(status: "succeeded", asset:, finished_at: Time.current)
          end
        end
        notify("succeeded", cost_micros: speech.cost_micros) if recorded
      end
    end

    def provenance(speech)
      { source: "voice_preview", voice_preview_id: preview.id, provider: preview.provider, model: preview.model,
        model_version: speech.model_version, voice_id: preview.voice_id, synthetic: true }
    end

    def fail_with(code, message)
      notify("failed", error_code: code) if preview.fail_with(code, message)
    end

    def notify(event, **payload)
      Rails.event.notify("audioos.voice_preview.#{event}", voice_preview_id: preview.id, provider: preview.provider, **payload)
    end
  end
end
