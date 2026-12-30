module VoicePreviews
  # Finds the preview of a voice, or accepts and queues a new one if the workspace can pay for it.
  class Request
    MAX_CHARACTERS = 300

    # Without a text, the voice says a sample in its language. The text is said as it is, without
    # the workspace's pronunciations, so that a new one can be tried before saving it.
    # Returns [ preview, created ].
    def self.call(workspace:, requester:, provider:, voice_id:, text: nil)
      adapter = AudioProviders.fetch(provider)
      model = adapter.default_model
      text = text.to_s.delete("\u0000").strip.presence || Sample.for(adapter.voices.find { _1.id == voice_id }&.language)
      raise DomainError.new("text_too_long", "A preview can have up to #{MAX_CHARACTERS} characters.") if text.length > MAX_CHARACTERS

      adapter.validate_speech_request!(text:, model:, voice_id:, options: {})
      key = { workspace:, provider:, model:, voice_id:, text: }
      obtain(key, requester:, max_cost_micros: adapter.max_cost_micros(text:, model:))
    end

    def self.obtain(key, requester:, max_cost_micros:)
      VoicePreview.transaction do
        preview = VoicePreview.lock.find_by(key)
        next [ preview, false ] if preview && !preview.failed?

        # Before it is queued, because from then on it counts as work in progress.
        Usage::Limit.check!(workspace_id: key[:workspace].id, costs: [ max_cost_micros ])
        preview ||= VoicePreview.new(**key, requested_by: requester)
        preview.max_cost_micros = max_cost_micros
        preview.enqueue
        [ preview, true ]
      end
    rescue ActiveRecord::RecordNotUnique # The same request, at the same moment.
      [ VoicePreview.find_by!(key), false ]
    end
    private_class_method :obtain
  end
end
