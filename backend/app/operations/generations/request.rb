module Generations
  # Accepts a speech generation request and queues it. The generation and its job are written in
  # one transaction, so neither can exist without the other.
  class Request
    Result = Data.define(:generation, :replayed)

    def self.call(...) = new(...).call

    # Raises what `call` would raise for a request that cannot be accepted, and queues nothing.
    def self.check(...) = new(...).check

    def initialize(segment:, requester:, provider: nil, model: nil, options: {}, idempotency_key: nil, correlation_id: nil)
      @segment = segment
      @requester = requester
      @provider_name = provider || AudioProviders.default_name
      @model = model
      @options = options
      @idempotency_key = idempotency_key
      @correlation_id = correlation_id
    end

    def call
      previous = find_previous
      return replay(previous) if previous

      Result.new(generation: create, replayed: false)
    rescue ActiveRecord::RecordNotUnique
      # A concurrent request with the same key won the race.
      replay(find_previous || raise)
    end

    def check = validated_inputs && nil

    private

    attr_reader :segment, :requester, :provider_name, :options, :idempotency_key, :correlation_id

    def validated_inputs
      provider # Refuse an unknown provider before blaming the speaker for having no voice there.
      speaker = segment.speaker ||
        raise(DomainError.new("speaker_missing", "Assign a speaker to the segment first."))
      voice_id = speaker.voice_id_for(provider_name) ||
        raise(DomainError.new("voice_mapping_missing", "The speaker has no voice for provider '#{provider_name}'."))
      options = provider.validate_speech_request!(text: segment.text, model:, voice_id:, options: self.options)
      { speaker:, voice_id:, options: }
    end

    def create
      inputs = validated_inputs
      generation = Generation.transaction do
        workspace.generations.create!(
          segment:, requested_by: requester, text: segment.text, provider: provider_name, model:, idempotency_key:,
          request_fingerprint: fingerprint, correlation_id:, **inputs
        ).tap { ExecuteJob.perform_later(_1.id) }
      end
      Rails.event.notify("audioos.generation.queued", generation_id: generation.id, provider: provider_name, model:)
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

    # What the client asked for, not the segment's text: a retry must find the original
    # generation even if the segment was edited in between.
    def fingerprint
      Digest::SHA256.hexdigest([ segment.id, provider_name, model, options.to_h.sort_by { |key, _| key.to_s } ].to_json)
    end

    def provider = @provider ||= AudioProviders.fetch(provider_name)
    def model = @model ||= provider.default_model
    def workspace = @workspace ||= segment.project.workspace
  end
end
