module Renders
  # Accepts a request to export a revision as one file, and queues it.
  class Request
    # Bounds the disk space and time that one render can take.
    MAX_DURATION = 2.hours
    MAX_SEGMENTS = 2_000

    Result = Data.define(:render, :replayed)

    def self.call(...) = new(...).call

    # settings: format, gap_ms and loudness_lufs, all optional.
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
        render = Render.create_or_find_by!(project_revision: revision, fingerprint: Render.fingerprint(settings)) do |record|
          record.assign_attributes(workspace_id: project.workspace_id, project:, requested_by: requester, settings:,
                                   correlation_id:)
        end
        replayed = !render.previously_new_record?
        replayed ? render.retry_if_failed : render.enqueue
        Result.new(render:, replayed:)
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
      return if arrangement.items.size <= MAX_SEGMENTS &&
        arrangement.duration_ms(gap_ms: settings[:gap_ms]) <= MAX_DURATION.in_milliseconds

      refuse("project_too_long", "An export is limited to #{MAX_DURATION.in_hours.to_i} hours and #{MAX_SEGMENTS} segments.")
    end

    def refuse(code, message) = raise(DomainError.new(code, message))
  end
end
