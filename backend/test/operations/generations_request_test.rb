require "test_helper"

class GenerationsRequestTest < ActiveSupport::TestCase
  setup { build_project }

  test "queues a generation with a copy of its inputs" do
    generation = nil
    assert_enqueued_with(job: Generations::ExecuteJob) { generation = request_generation(options: { speed: 1.5 }) }

    assert generation.queued?
    assert_equal [ @segment.text, "mock", "mock-tts-1", "mock-alto", { "speed" => 1.5 } ],
                 generation.values_at(:text, :provider, :model, :voice_id, :options)
  end

  test "the same idempotency key returns the original, even after the segment was edited" do
    first = request_generation(idempotency_key: "abc")
    Segments::Update.call(segment: @segment, author: @user, attributes: { text: "Edited" })

    assert_no_enqueued_jobs do
      result = Generations::Request.call(segment: @segment.reload, requester: @user, idempotency_key: "abc")
      assert result.replayed
      assert_equal first, result.generation
    end
  end

  test "an idempotency key cannot be reused for a different request" do
    request_generation(idempotency_key: "abc")

    assert_refused("idempotency_key_reused") { request_generation(idempotency_key: "abc", options: { speed: 2 }) }
  end

  test "refuses what the provider cannot do before queuing anything" do
    assert_refused("unknown_provider") { request_generation(provider: "nope") }
    assert_refused("unknown_model") { request_generation(model: "nope") }
    assert_refused("invalid_options") { request_generation(options: { speed: 9 }) }
    assert_refused("invalid_options") { request_generation(options: { mood: 1 }) }

    Segments::Update.call(segment: @segment, author: @user, attributes: { text: "a" * 5_001 })
    assert_refused("text_too_long") { request_generation }
    assert_equal 0, Generation.count
  end

  test "requires a speaker with a voice for the provider" do
    @speaker.voices.destroy_all
    assert_refused("voice_mapping_missing") { request_generation }

    Segments::Update.call(segment: @segment, author: @user, attributes: { speaker_id: nil })
    assert_refused("speaker_missing") { request_generation }
  end

  test "a speaker can only be mapped to a voice in the provider's catalogue" do
    assert_refused("unknown_voice") { Speakers::MapVoice.call(speaker: @speaker, provider: "mock", voice_id: "cloned") }
  end

  private

  def assert_refused(code, &) = assert_equal(code, assert_raises(DomainError, &).code)
end
