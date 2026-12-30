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
        # Fills in settings that did not exist when the render was requested.
        settings = Settings.call(render.settings)
        mixdown = AudioProcessing::Mixdown.new(tracks: download(directory), directory:, time_limit: TIME_LIMIT,
                                               **settings.except(:files))
        times = segment_times(mixdown)
        if settings[:files] == "mix"
          format = AudioProcessing::Mixdown::FORMATS.fetch(settings[:format])
          store(mixdown.mix, times, extension: format.extension, mime_type: format.mime_type)
        else
          package = Package.new(mixdown:, arrangement:, times:, path: File.join(directory, "package.zip"))
          info = package.write(settings[:files])
          store(package.path, times, extension: "zip", mime_type: "application/zip", info:)
        end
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
        clips = items.map { AudioProcessing::Mixdown::Clip.new(path: paths.fetch(_1.asset), effects: _1.effects, pause_ms: _1.pause_ms) }
        AudioProcessing::Mixdown::Track.new(clips:, duck_db: items.first.duck_db)
      end
    end

    # Only of what is spoken, because subtitles are made from it.
    def segment_times(mixdown)
      arrangement.items.zip(mixdown.spans.flatten).select { |item, _| item.spoken }
                 .to_h { |item, span| [ item.segment_id, [ span.start_ms, span.finish_ms ] ] }
    end

    def store(path, segment_times, extension:, mime_type:, info: AudioProcessing::Probe.file(path))
      name = revision.snapshot["project"]["name"].parameterize.first(80).presence || "audio"
      recorded = Assets::Store.call(path:, filename: "#{name}-r#{revision.number}.#{extension}",
                                    mime_type:, info:) do |upload|
        render.while_owned do
          asset = upload.record!(workspace_id: render.workspace_id, kind: "render", provenance:, licensing:)
          render.update!(status: "succeeded", asset:, segment_times:, finished_at: Time.current)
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
