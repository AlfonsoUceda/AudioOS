module Generations
  # Accepts a speech generation request and queues it. The generation and its job are written in
  # one transaction, so neither can exist without the other.
  class Request
    Result = Data.define(:generation, :replayed)

    def self.call(...) = new(...).call

    # Raises what `call` would raise for a request that cannot be accepted, and queues nothing. Returns
    # the most it can cost, or nil if unknown. The caller checks the total against the spending limit.
    def self.check(...) = new(...).check

    def initialize(segment:, requester:, provider: nil, model: nil, options: {}, idempotency_key: nil, correlation_id: nil)
      @segment = segment
      @requester = requester
      @requested_provider = provider
      @requested_model = model
      @options = options
      @idempotency_key = idempotency_key
      @correlation_id = correlation_id
    end

    def call
      segment.require_speech!
      previous = find_previous
      return replay(previous) if previous

      Result.new(generation: create, replayed: false)
    rescue ActiveRecord::RecordNotUnique
      # A concurrent request with the same key won the race.
      replay(find_previous || raise)
    end

    def check
      segment.require_speech!
      route[:max_cost_micros]
    end

    private

    attr_reader :segment, :requester, :requested_provider, :requested_model, :options, :idempotency_key, :correlation_id

    # Picks the provider and checks the request against it. Without a named provider, the first
    # enabled one that has a voice for the speaker and accepts the request is used.
    def route
      candidates = candidate_names # Refuse an unknown provider before blaming the speaker.
      speaker = segment.speaker ||
        raise(DomainError.new("speaker_missing", "Assign a speaker to the segment first."))
      voices = speaker.voices.pluck(:provider, :voice_id).to_h.slice(*candidates)
      if voices.empty?
        names = candidates.to_sentence(two_words_connector: " or ", last_word_connector: ", or ")
        raise DomainError.new("voice_mapping_missing", "The speaker has no voice for provider #{names}.")
      end

      first_accepted(candidates & voices.keys) { |name| inputs_for(name, speaker, voices[name]) }
    end

    def candidate_names
      return [ requested_provider ] if requested_provider && AudioProviders.fetch(requested_provider)

      names = AudioProviders.registry.names
      raise DomainError.new("unknown_provider", "No speech provider is configured.") if names.empty?
      return names unless requested_model

      names.select { AudioProviders.fetch(_1).model?(requested_model) }.presence ||
        raise(DomainError.new("unknown_model", "Unknown model '#{requested_model}'."))
    end

    def inputs_for(name, speaker, voice_id)
      provider = AudioProviders.fetch(name)
      model = requested_model || provider.default_model
      options = provider.validate_speech_request!(text: said, model:, voice_id:, options: self.options)
      { provider: name, model:, speaker:, voice_id:, options:, max_cost_micros: provider.max_cost_micros(text: said, model:) }
    end

    def said = @said ||= Pronunciations::Apply.call(workspace, segment.text)

    # If every provider refuses, the preferred one's reason is reported.
    def first_accepted(names)
      refusal = nil
      names.each do |name|
        return yield(name)
      rescue DomainError => error
        refusal ||= error
      end
      raise refusal
    end

    def create
      inputs = route
      generation = Generation.transaction do
        Usage::Limit.check!(workspace_id: workspace.id, costs: [ inputs[:max_cost_micros] ])
        workspace.generations.create!(
          segment:, requested_by: requester, text: segment.text, spoken_text: (said unless said == segment.text), idempotency_key:,
          request_fingerprint: fingerprint, correlation_id:, **inputs
        ).tap { ExecuteJob.perform_later(_1.id) }
      end
      Rails.event.notify("audioos.generation.queued", generation_id: generation.id,
                         provider: generation.provider, model: generation.model)
      generation
    end

    def find_previous
      workspace.generations.find_by(idempotency_key:) if idempotency_key
    end

    def replay(generation)
      return Result.new(generation:, replayed: true) if generation.request_fingerprint == fingerprint

      raise DomainError.new("idempotency_key_reused",
                            "This idempotency key was already used for a different request.", status: :conflict)
    end

    # What the client asked for, not the segment's text or the chosen provider: a retry must find
    # the original generation even if the segment or the enabled providers changed in between.
    def fingerprint
      Digest::SHA256.hexdigest([ segment.id, requested_provider, requested_model,
                                  options.to_h.sort_by { |key, _| key.to_s } ].to_json)
    end

    def workspace = @workspace ||= segment.project.workspace
  end
end
