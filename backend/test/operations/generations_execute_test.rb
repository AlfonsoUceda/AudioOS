require "test_helper"

class GenerationsExecuteTest < ActiveSupport::TestCase
  setup { build_project }

  test "stores the audio as an asset with measured metadata and provenance" do
    generation = generate
    asset = generation.asset
    bytes = asset.blob.download

    assert generation.succeeded?
    assert_equal [ "audio/wav", "pcm_s16le", 24_000, 1 ], asset.values_at(:mime_type, :codec, :sample_rate, :channels)
    assert_equal ((bytes.bytesize - 44) / 48.0).round, asset.duration_ms
    assert_equal bytes.bytesize, asset.byte_size
    assert_equal Digest::SHA256.hexdigest(bytes), asset.sha256
    assert_equal generation.id, asset.provenance["generation_id"]
    assert_equal generation, @segment.reload.current_generation
    assert_equal "generation.completed", @project.revisions.order(:number).last.operation
  end

  test "a duplicate job does not call the provider again" do
    provider = ScriptedProvider.install { }
    generation = generate
    Generations::Execute.call(generation.id)

    assert_equal 1, provider.calls
    assert_equal 1, Asset.count
  end

  test "editing the text makes the audio stale and regenerating keeps the old asset" do
    first = generate
    Segments::Update.call(segment: @segment, author: @user, attributes: { text: "New words" })
    assert_equal "stale", @segment.reload.audio_status

    second = generate
    assert_equal "current", @segment.reload.audio_status
    assert_not_equal first.asset_id, second.asset_id
    assert first.asset.blob.service.exist?(first.asset.blob.key)
  end

  test "audio for text that changed meanwhile is kept but not selected" do
    ScriptedProvider.install do
      Segments::Update.call(segment: @segment, author: @user, attributes: { text: "Edited while generating" })
    end
    generation = generate

    assert generation.succeeded?
    assert_nil @segment.reload.current_generation
  end

  test "an older take that finishes last does not replace a newer one" do
    older = request_generation
    newer = generate
    Generations::Execute.call(older.id)

    assert older.reload.succeeded?
    assert_equal newer, @segment.reload.current_generation
  end

  test "transient failures are retried until one succeeds" do
    ScriptedProvider.install { |call| raise AudioProviders::TransientError, "Busy" if call < 3 }
    generation = request_generation
    perform_enqueued_jobs

    3.times { perform_enqueued_jobs }
    generation.reload
    assert generation.succeeded?
    assert_equal 3, generation.attempts
    assert_nil generation.error_code
  end

  test "retries stop at the attempt limit" do
    provider = ScriptedProvider.install { raise AudioProviders::TransientError, "Busy" }
    generation = request_generation
    6.times { perform_enqueued_jobs }

    assert generation.reload.failed?
    assert_equal "provider_unavailable", generation.error_code
    assert_equal Generations::Execute::MAX_ATTEMPTS, provider.calls
  end

  test "permanent failures are not retried" do
    provider = ScriptedProvider.install { raise AudioProviders::Error.new("Blocked", code: "content_rejected") }
    generation = generate

    assert_equal [ "failed", "content_rejected", 1 ], [ generation.status, generation.error_code, provider.calls ]
  end

  test "a provider result that is not audio fails the generation" do
    ScriptedProvider.install do
      AudioProviders::Speech.new(audio: "<html>", mime_type: "audio/wav", extension: "wav", request_id: nil,
                                 model_version: nil, cost_micros: nil, cost_currency: nil, licensing: {})
    end

    assert_equal "invalid_audio", generate.error_code
    assert_equal 0, Asset.count
  end

  test "an unexpected error fails the generation and is still raised" do
    ScriptedProvider.install { raise "bug" }
    generation = request_generation

    assert_raises(RuntimeError) { Generations::Execute.call(generation.id) }
    assert_equal "internal_error", generation.reload.error_code
  end

  test "stalled generations fail, and a late result is discarded with its file" do
    ScriptedProvider.install do
      Generation.update_all(started_at: 1.hour.ago)
      Generations::FailStalled.call
    end
    generation = generate

    assert_equal [ "failed", "stalled" ], [ generation.status, generation.error_code ]
    assert_equal [ 0, 0 ], [ Asset.count, ActiveStorage::Blob.count ]
  end
end
