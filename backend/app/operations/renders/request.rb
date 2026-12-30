module Renders
  # Accepts a request to export a revision, and queues it.
  class Request
    # Bounds the disk space and time that one render can take.
    MAX_DURATION = 2.hours
    MAX_SEGMENTS = 2_000
    # Separate files repeat the length of the project. This keeps a ZIP of WAV files under 4 GB,
    # which every program can open.
    MAX_SEPARATE_DURATION = 3.hours

    Result = Data.define(:render, :replayed)

    def self.call(...) = new(...).call

    # settings: files, format, gap_ms and loudness_lufs, all optional.
    def initialize(project:, requester:, revision_number: nil, settings: {}, include_outdated: false, correlation_id: nil)
      @project = project
      @requester = requester
      @revision = project.revisions.find_by!(number: revision_number || project.head_revision_number)
      @settings = settings
      @include_outdated = include_outdated
      @correlation_id = correlation_id
    end

    def call
      @settings = Settings.call(settings)
      validate_audio(Arrangement.new(revision))
      Render.transaction do
        render, created = Render.obtain(project_revision: revision, fingerprint: Render.fingerprint(settings)) do |record|
          record.assign_attributes(workspace_id: project.workspace_id, project:, requested_by: requester, settings:,
                                   correlation_id:)
        end
        Result.new(render:, replayed: !created)
      end
    end

    private

    attr_reader :project, :requester, :revision, :settings, :correlation_id

    # An export that silently lacks a line, or says an old one, could reach a client.
    def validate_audio(arrangement)
      refuse("nothing_to_render", "The project has no segments.") if arrangement.items.empty?
      if (count = arrangement.missing.size).positive?
        refuse("audio_missing", "#{count} #{'segment'.pluralize(count)} without audio. Generate the audio first.")
      end
      if !@include_outdated && (count = arrangement.outdated.size).positive?
        refuse("audio_outdated", "#{count} #{'segment'.pluralize(count)} with audio that is out of date. " \
                                 "Generate again, or export with the audio as it is.")
      end
      validate_length(arrangement, **settings.slice(:files, :gap_ms))
    end

    def validate_length(arrangement, files:, gap_ms:)
      if arrangement.items.size > MAX_SEGMENTS || arrangement.duration_ms(gap_ms:) > MAX_DURATION.in_milliseconds
        refuse("project_too_long", "An export is limited to #{MAX_DURATION.in_hours.to_i} hours and #{MAX_SEGMENTS} segments.")
      end
      return if files == "mix" || arrangement.separate_duration_ms(files:, gap_ms:) <= MAX_SEPARATE_DURATION.in_milliseconds

      refuse("project_too_long", "Separate files are limited to #{MAX_SEPARATE_DURATION.in_hours.to_i} hours in total. " \
                                 "Export one file instead.")
    end

    def refuse(code, message) = raise(DomainError.new(code, message))
  end
end
