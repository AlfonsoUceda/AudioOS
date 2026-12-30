module Generations
  # Runs one queued generation: claim, call the provider, store the audio, record the outcome.
  # No transaction is held open during the provider call.
  class Execute
    MAX_ATTEMPTS = 4

    def self.call(generation_id) = new(generation_id).call

    def initialize(generation_id)
      @generation_id = generation_id
    end

    def call
      return unless claim
      Usage::Limit.check_start!(generation)

      speech = provider.generate_speech(
        text: generation.text, voice_id: generation.voice_id, model: generation.model, options: generation.options
      )
      latency_ms = ((Time.current - generation.started_at) * 1000).round
      Usage::Record.speech(generation:, speech:)
      store(speech, AudioProcessing::Probe.call(speech.audio), latency_ms)
    rescue AudioProviders::TransientError => error
      generation.attempts < MAX_ATTEMPTS ? retry_later(error) : fail_with(error.code, error.message)
    rescue AudioProviders::Error => error
      fail_with(error.code, error.message)
    rescue AudioProcessing::InvalidAudio => error
      fail_with("invalid_audio", error.message)
    rescue DomainError => error
      fail_with(error.code, error.message) # For example, the provider was disabled or the spending limit lowered while this waited.
    rescue StandardError => error
      fail_with("internal_error", "The generation failed unexpectedly.") if generation
      raise error
    end

    private

    attr_reader :generation

    def provider = AudioProviders.fetch(generation.provider)

    # Moves queued -> processing exactly once per attempt, so a duplicate job does nothing.
    def claim
      claimed = Generation.where(id: @generation_id, status: "queued")
                          .update_all([ "status = 'processing', attempts = attempts + 1, started_at = :now, updated_at = :now",
                                        { now: Time.current } ])
      return false if claimed.zero?

      @generation = Generation.find(@generation_id)
      true
    end

    def store(speech, audio_info, latency_ms)
      blob = ActiveStorage::Blob.create_and_upload!(
        io: StringIO.new(speech.audio), identify: false, content_type: speech.mime_type,
        filename: "#{generation.id}.#{speech.extension}"
      )
      recorded = false
      Revisions::Commit.call(project: generation.segment.project, author: generation.requested_by,
                             operation: "generation.completed",
                             details: { generation_id: generation.id, segment_id: generation.segment_id }) do
        recorded = while_owned do
          asset = create_asset(speech, audio_info, blob)
          generation.update!(status: "succeeded", asset:, finished_at: Time.current, provider_latency_ms: latency_ms,
                             provider_request_id: speech.request_id, model_version: speech.model_version,
                             cost_micros: speech.cost_micros, cost_currency: speech.cost_currency,
                             error_code: nil, error_message: nil)
          select_for_segment
          Webhooks::Publish.generation(generation)
        end
      end
      notify("succeeded", latency_ms:, byte_size: blob.byte_size, cost_micros: speech.cost_micros) if recorded
    ensure
      blob.purge if blob && !recorded
    end

    def create_asset(speech, info, blob)
      Asset.create!(
        workspace_id: generation.workspace_id, blob:, kind: "generated_speech", mime_type: speech.mime_type,
        codec: info.codec, duration_ms: info.duration_ms, sample_rate: info.sample_rate, channels: info.channels,
        byte_size: speech.audio.bytesize, sha256: Digest::SHA256.hexdigest(speech.audio),
        licensing: speech.licensing,
        provenance: {
          source: "generation", generation_id: generation.id, provider: generation.provider, model: generation.model,
          model_version: speech.model_version, voice_id: generation.voice_id, options: generation.options,
          synthetic: true
        }
      )
    end

    # The segment may have been edited, or a newer take finished, while this one was running.
    # In that case the audio is kept in the history without replacing the segment's current take.
    def select_for_segment
      segment = Segment.find(generation.segment_id)
      return if segment.discarded? || !generation.made_from?(segment)

      current = segment.current_generation
      return if current&.made_from?(segment) && current.created_at > generation.created_at

      segment.update!(current_generation: generation)
      Effects::Prepare.call(segment)
    end

    def retry_later(error)
      retrying = while_owned do
        generation.update!(status: "queued", error_code: error.code, error_message: error.message)
        ExecuteJob.set(wait: (2**generation.attempts).seconds).perform_later(generation.id)
      end
      notify("retry_scheduled", error_code: error.code) if retrying
    end

    def fail_with(code, message)
      failed = while_owned do
        generation.update!(status: "failed", error_code: code, error_message: message, finished_at: Time.current)
        Webhooks::Publish.generation(generation)
      end
      notify("failed", error_code: code) if failed
    end

    # Yields only if this attempt still owns the generation; it may have been declared stalled.
    def while_owned
      Generation.transaction do
        attempt = generation.attempts
        generation.reload.lock!
        next false unless generation.processing? && generation.attempts == attempt

        yield
        true
      end
    end

    def notify(event, **payload)
      Rails.event.notify("audioos.generation.#{event}", generation_id: generation.id, provider: generation.provider,
                         model: generation.model, attempt: generation.attempts, **payload)
    end
  end
end
