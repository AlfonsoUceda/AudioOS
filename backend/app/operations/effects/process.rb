module Effects
  # Applies a processed take's effects to a copy of its source. The source is never modified.
  class Process
    def self.call(take_id)
      take = ProcessedTake.claim(take_id)
      new(take).call if take
    end

    def initialize(take)
      @take = take
    end

    def call
      Dir.mktmpdir("effects") do |directory|
        output = File.join(directory, "output.wav")
        source.blob.open do |input|
          AudioProcessing::Ffmpeg.run(
            *AudioProcessing::Ffmpeg.input(input.path), "-map", "0:a:0", "-map_metadata", "-1",
            "-af", AudioProcessing::Effects.filter_graph(take.effects), "-ar", source.sample_rate, "-c:a", "pcm_s16le", output
          )
        end
        store(output)
      end
    rescue AudioProcessing::ProcessingFailed, AudioProcessing::InvalidAudio
      fail_with("processing_failed", "The effects could not be applied to this audio.")
    rescue StandardError => error
      fail_with("internal_error", "Applying the effects failed unexpectedly.")
      raise error
    end

    private

    attr_reader :take

    def source = take.source_asset

    def store(path)
      recorded = Assets::Store.call(path:, filename: "#{take.id}.wav", mime_type: "audio/wav") do |upload|
        take.while_owned do
          asset = upload.record!(workspace_id: take.workspace_id, kind: "processed_speech",
                                 licensing: source.licensing, provenance:)
          take.update!(status: "succeeded", asset:, finished_at: Time.current)
        end
      end
      return unless recorded

      notify("succeeded", processing_ms: ((take.finished_at - take.started_at) * 1000).round,
                          byte_size: take.asset.byte_size)
    end

    def provenance
      {
        source: "effects", source_asset_id: source.id, effects: take.effects,
        effects_version: AudioProcessing::Effects::VERSION, engine: "ffmpeg #{AudioProcessing::Ffmpeg.version}",
        synthetic: source.provenance["synthetic"]
      }
    end

    def fail_with(code, message)
      notify("failed", error_code: code) if take.fail_with(code, message)
    end

    def notify(event, **payload)
      Rails.event.notify("audioos.effects.#{event}", processed_take_id: take.id, attempt: take.attempts, **payload)
    end
  end
end
