module Renders
  # Runs one queued render. It works from the original takes and the revision's effects, so it
  # does not depend on the processed takes made for listening.
  class Execute
    # Must stay below BackgroundWork::STALLED_AFTER.
    TIME_LIMIT = 45.minutes

    def self.call(render_id)
      render = Render.claim(render_id)
      new(render).call if render
    end

    def initialize(render)
      @render = render
      @arrangement = Arrangement.new(render.project_revision)
    end

    def call
      Dir.mktmpdir("render") do |directory|
        settings = render.settings.symbolize_keys
        path = AudioProcessing::Mixdown.call(tracks: download(directory), directory:, time_limit: TIME_LIMIT, **settings)
        store(path, AudioProcessing::Mixdown::FORMATS.fetch(settings[:format]))
      end
    rescue AudioProcessing::ProcessingFailed, AudioProcessing::InvalidAudio
      fail_with("processing_failed", "The project could not be exported.")
    rescue StandardError => error
      fail_with("internal_error", "The export failed unexpectedly.")
      raise error
    end

    private

    attr_reader :render, :arrangement

    def revision = render.project_revision
    def sources = arrangement.items.map(&:asset).uniq

    def download(directory)
      paths = sources.to_h do |asset|
        path = File.join(directory, "source-#{asset.id}")
        File.open(path, "wb") { |file| asset.blob.download { file.write(_1) } }
        [ asset, path ]
      end
      arrangement.tracks.map do |items|
        items.map { AudioProcessing::Mixdown::Clip.new(path: paths.fetch(_1.asset), effects: _1.effects) }
      end
    end

    def store(path, format)
      name = revision.snapshot["project"]["name"].parameterize.first(80).presence || "audio"
      recorded = Assets::Store.call(path:, filename: "#{name}-r#{revision.number}.#{format.extension}",
                                    mime_type: format.mime_type) do |upload|
        render.while_owned do
          asset = upload.record!(workspace_id: render.workspace_id, kind: "render", provenance:, licensing:)
          render.update!(status: "succeeded", asset:, finished_at: Time.current)
          render.announce
        end
      end
      return unless recorded

      notify("succeeded", processing_ms: ((render.finished_at - render.started_at) * 1000).round,
                          duration_ms: render.asset.duration_ms, byte_size: render.asset.byte_size)
    end

    def provenance
      {
        source: "render", render_id: render.id, project_id: render.project_id, revision: revision.number,
        settings: render.settings, source_asset_ids: sources.map(&:id),
        mixdown_version: AudioProcessing::Mixdown::VERSION, effects_version: AudioProcessing::Effects::VERSION,
        engine: "ffmpeg #{AudioProcessing::Ffmpeg.version}", synthetic: sources.any? { _1.provenance["synthetic"] }
      }
    end

    # The file is bound by the terms of everything in it.
    def licensing = { sources: sources.map(&:licensing).uniq }

    def fail_with(code, message)
      notify("failed", error_code: code) if render.fail_with(code, message)
    end

    def notify(event, **payload)
      Rails.event.notify("audioos.render.#{event}", render_id: render.id, attempt: render.attempts, **payload)
    end
  end
end
