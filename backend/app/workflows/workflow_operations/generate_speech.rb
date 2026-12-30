module WorkflowOperations
  class GenerateSpeech < Base
    include Selection

    MAX_SEGMENTS = 500

    def description
      "Generate audio for segments that have none, or whose text or speaker changed. A person approves the amount first."
    end

    def needs_approval? = true

    def normalize(params, workspace:)
      allow!(params, "provider", "model", "options", "only")
      { "provider" => provider(params["provider"]), "model" => model(params["provider"], params["model"]),
        "options" => options(params.fetch("options", {})), "only" => normalize_selection(params["only"], workspace) }
    end

    def start(step, approval: nil)
      waiting_for, wanted = plan(step)
      if wanted.size > MAX_SEGMENTS
        raise DomainError.new("too_many_segments", "One step can generate at most #{MAX_SEGMENTS} segments.")
      end

      requests = wanted.map { |segment| request(step, segment, approval) }
      costs = requests.map { Generations::Request.check(**_1) }
      Usage::Limit.check!(workspace_id: step.workflow_run.workspace_id, costs:)
      cost_micros = Usage::Price.total(costs)
      # A price can rise between the question and the answer, for example with another provider.
      return ask(wanted, cost_micros) if wanted.any? && (approval.nil? || Usage::Price.risen?(approval.estimate, cost_micros))

      ids = waiting_for.map(&:id) + requests.map { Generations::Request.call(**_1).generation.id }
      ids.empty? ? Outcome.done(generation_ids: ids) : Outcome.waiting(generation_ids: ids)
    end

    def check(step)
      generations = Generation.where(id: step.output["generation_ids"]).order(:created_at, :id).to_a
      return Outcome.waiting(**step.output.symbolize_keys) if generations.any?(&:running?)

      failed = generations.select(&:failed?)
      return Outcome.done(**step.output.symbolize_keys) if failed.empty?

      Outcome.failed("generation_failed", "#{failed.size} of #{generations.size} segments failed: #{failed.first.error_message}")
    end

    # Fewer segments than approved are fine, for example when someone generated one by hand.
    def covered?(step, approval) = scope(plan(step).last) <= approval.scope

    private

    # Returns the generations that are already on their way, and the segments that need a new one.
    def plan(step)
      segments = selected_segments(step).reject { _1.audio_status == "current" }
      latest = Generation.latest_by_segment(segments.map(&:id))
      running, wanted = segments.partition { |segment| latest[segment.id]&.then { _1.running? && _1.made_from?(segment) } }
      [ running.map { latest[_1.id] }, wanted ]
    end

    # Whoever approved the cost is the one who requested the audio.
    def request(step, segment, approval)
      run = step.workflow_run
      provider, model, options = step.params.values_at("provider", "model", "options")
      { segment:, requester: approval&.decided_by || run.requested_by, provider:, model:, options:,
        correlation_id: run.correlation_id }
    end

    def ask(segments, cost_micros)
      characters = segments.sum { _1.text.length }
      Outcome.needs_approval(
        kind: "cost", scope: scope(segments), estimate: { generations: segments.size, characters:, cost_micros: },
        message: "Generate audio for #{segments.size} #{'segment'.pluralize(segments.size)} (#{characters} characters)."
      )
    end

    # What decides the price and the result: the text, the speaker and the speaker's voices.
    def scope(segments)
      segments.to_h do |segment|
        voices = segment.speaker&.voices.to_a.map { [ _1.provider, _1.voice_id ] }.sort
        [ segment.id, Digest::SHA256.hexdigest([ segment.text, segment.speaker_id, voices ].to_json) ]
      end
    end

    def provider(name) = name && AudioProviders.fetch(name) && name

    def model(provider, id)
      return if id.nil?

      adapters = provider ? [ AudioProviders.fetch(provider) ] : AudioProviders.registry.each.map(&:last)
      adapters.any? { _1.model?(id) } ? id : refuse("Unknown model '#{id.to_s.truncate(50)}'.")
    end

    # Which options exist depends on the provider, so the rest is checked when the step runs.
    def options(value)
      return value if value.is_a?(Hash) && value.all? { |key, setting| key.match?(/\A\w{1,50}\z/) && setting.is_a?(Numeric) }

      refuse("'options' must be names with numbers.")
    end
  end
end
