require "test_helper"

class MultipleProvidersTest < ActiveSupport::TestCase
  setup do
    build_project
    OtherProvider.install
  end

  test "one project uses two providers, and exports as one file" do
    guest = Speakers::Create.call(workspace: @workspace, name: "Guest", voices: [ { provider: "other", voice_id: "other-1" } ])
    reply = Segments::Create.call(track: @track, author: @user, text: "Glad to be here", speaker_id: guest.id)

    assert_equal %w[mock other], [ generate(@segment), generate(reply) ].map(&:provider)
    render = Renders::Request.call(project: @project.reload, requester: @user).render
    perform_enqueued_jobs
    assert render.reload.succeeded?
    assert_operator render.asset.duration_ms, :>, @project.tracks.flat_map(&:segments).sum { _1.current_generation.asset.duration_ms }
  end

  test "changing a speaker's provider leaves the project as it was" do
    generate
    before = content
    @speaker.voices.destroy_all
    Speakers::MapVoice.call(speaker: @speaker, provider: "other", voice_id: "other-2")

    assert_equal "other", generate.provider
    assert_equal before, content
  end

  test "without a named provider, the preferred one that accepts the request is used" do
    Speakers::MapVoice.call(speaker: @speaker, provider: "other", voice_id: "other-1")

    assert_equal "mock", request_generation.provider
    assert_equal "other", request_generation(provider: "other").provider
    assert_equal "other", request_generation(model: "other-tts").provider

    AudioProviders.registry = AudioProviders::Registry.new("other" => OtherProvider.new, "mock" => AudioProviders::Mock.new)
    assert_equal "other", request_generation.provider
    assert_equal "mock", request_generation(options: { speed: 1.5 }).provider
    Segments::Update.call(segment: @segment, author: @user, attributes: { text: "a" * 101 })
    assert_equal "mock", request_generation.provider
  end

  test "a named provider is never replaced by another" do
    Speakers::MapVoice.call(speaker: @speaker, provider: "other", voice_id: "other-1")

    error = assert_raises(DomainError) { request_generation(provider: "other", options: { speed: 1.5 }) }
    assert_equal "invalid_options", error.code
  end

  test "a retry finds the original even if another provider is preferred by then" do
    first = request_generation(idempotency_key: "abc")
    AudioProviders.registry = AudioProviders::Registry.new("other" => OtherProvider.new)

    assert_equal first, request_generation(idempotency_key: "abc")
  end

  test "a provider disabled while its generation waited fails it with a clear reason" do
    generation = request_generation
    AudioProviders.registry = AudioProviders::Registry.new("other" => OtherProvider.new)
    Generations::Execute.call(generation.id)

    assert_equal [ "failed", "unknown_provider" ], generation.reload.values_at(:status, :error_code)
  end

  private

  # The latest snapshot, without the take each segment uses.
  def content
    @project.revisions.order(:number).last.snapshot.tap do |snapshot|
      snapshot["tracks"].each { |track| track["segments"].each { _1.except!("generation_id", "asset_id") } }
    end
  end
end
