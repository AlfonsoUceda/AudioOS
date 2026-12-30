module Agents
  # Runs a plan's steps as a single project revision: all of them happen, or none.
  #
  # A preview runs the same steps and rolls them back, so what a person approves is what the
  # domain really does. Only speech generation is simulated, because it costs money.
  class Run
    MAX_GENERATIONS = 60
    Outcome = Data.define(:steps, :changes, :revision_number, :generation_ids, :estimate)

    def self.preview(**options)
      outcome = nil
      Project.transaction(requires_new: true) do
        outcome = new(**options, preview: true).call
        raise ActiveRecord::Rollback
      end
      outcome
    end

    def self.apply(**options) = new(**options, preview: false).call

    attr_reader :project, :author

    # steps: [{ tool:, arguments: }]
    def initialize(session:, author:, steps:, preview:)
      @session = session
      @author = author
      @steps = steps.map { |step| step.to_h.symbolize_keys.slice(:tool, :arguments) }
      @preview = preview
      @project = Project.find(session.project_id) # Not shared, because a preview leaves it changed.
      @generation_ids = []
      @estimate = { generations: 0, characters: 0 }
      @costs = []
    end

    def call
      before = project.head_revision_number
      @numbers = project.tracks.flat_map { |track| track.segments.map(&:id) }.each.with_index(1).to_h
      described = results = nil
      Revisions::Commit.call(project:, author:, operation: "agent.applied", details: { agent_session_id: @session.id }) do
        described, results = @steps.map { perform(_1) }.transpose
        # Applying checks each generation as it is requested.
        Usage::Limit.check!(workspace_id: project.workspace_id, costs: @costs) if @preview
      end
      Outcome.new(steps: described, changes: comparison(results) || compare(before),
                  estimate: @estimate.merge(cost_micros: Usage::Price.total(@costs)),
                  revision_number: (project.head_revision_number unless project.head_revision_number == before),
                  generation_ids: @generation_ids)
    end

    # Lookups for tools. Anything outside the project or its workspace is not found.
    def segment(id) = Segment.kept.where(track_id: project.all_tracks.kept.select(:id)).find(id)
    def track(id) = project.all_tracks.kept.find(id)
    def speaker(id) = project.workspace.speakers.find(id)
    def revision(number) = project.revisions.find_by!(number:)
    def label(segment_id) = @numbers[segment_id] ? "segment #{@numbers[segment_id]}" : "a segment"

    def generate(segment, options)
      return if already_generated?(segment, options)
      if (@estimate[:generations] += 1) > MAX_GENERATIONS
        raise DomainError.new("plan_too_large", "One request can generate at most #{MAX_GENERATIONS} segments.")
      end

      @estimate[:characters] += segment.text.length
      request = { segment:, requester: author, options:, correlation_id: @session.correlation_id }
      return @costs << Generations::Request.check(**request) if @preview

      generation = Generations::Request.call(**request).generation
      @costs << generation.max_cost_micros
      @generation_ids << generation.id
    end

    # Costs nothing and belongs to the same database transaction, so a preview can really run it.
    def export(format)
      Renders::Request.call(project:, requester: author, settings: { format: }, correlation_id: @session.correlation_id)
    end

    private

    def perform(step)
      tool = AgentTools.fetch(step[:tool])
      args = tool.validate!(step[:arguments])
      if tool.alone? && @steps.many?
        raise DomainError.new("invalid_plan", "Comparing or exporting cannot be combined with other steps.")
      end

      described = step.merge(summary: tool.summary(self, args), warning: tool.warning(self, args))
      result = tool.call(self, args)
      [ described, (result if tool.read_only?) ]
    end

    def comparison(results) = results.first

    def compare(before)
      Revisions::Compare.call(from: revision(before), to: revision(project.head_revision_number))
    end

    # Someone may have generated the same thing since the person asked. Do not pay twice.
    def already_generated?(segment, options)
      return false if options.any?

      latest = segment.generations.order(created_at: :desc, id: :desc).first
      return false if latest.nil? || latest.failed? || !latest.made_from?(segment)

      latest.running? || latest.created_at > @session.created_at
    end
  end
end
