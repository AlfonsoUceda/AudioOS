require "test_helper"

class VoicePreviewsTest < ActiveSupport::TestCase
  setup do
    build_project
    OtherProvider.install
  end

  test "a preview is made once per voice and text, and its cost is recorded without a project" do
    preview, created = request
    assert created
    perform_enqueued_jobs
    assert preview.reload.succeeded?
    assert_equal [ "voice_preview", true ], [ preview.asset.kind, preview.asset.provenance["synthetic"] ]
    cost = preview.text.length * 30
    assert_equal [ nil, 1, preview.text.length, cost ], UsageRecord.sole.values_at(:project_id, :attempt, :characters, :cost_micros)

    assert_equal [ preview, false ], request
    assert request(text: "Another").last
    assert request(voice_id: "other-2").last
    today = Time.now.utc.to_date
    assert_equal [ [ nil, 1, cost ] ], Usage::Report.call(workspace: @workspace, from: today, to: today).map { [ _1.project_name, _1.calls, _1.cost_micros ] }
  end

  test "previews count towards the spending limit, while they wait and afterwards" do
    limit(1_000)
    preview, = request(text: "x" * 30)
    assert_equal [ 0, 900 ], month.values_at(:spent_micros, :reserved_micros)
    assert_refused("spending_limit_reached") { request(text: "Too much") }
    Speakers::MapVoice.call(speaker: @speaker, provider: "other", voice_id: "other-1")
    assert_refused("spending_limit_reached") { request_generation(provider: "other") }
    assert_equal 1, VoicePreview.count

    perform_enqueued_jobs
    assert_equal [ 900, 0 ], month.values_at(:spent_micros, :reserved_micros)
    assert_equal [ preview, false ], request(text: "x" * 30), "Hearing it again is free"
    assert_refused("spending_limit_reached") { request(text: "Too much") }
    assert VoicePreviews::Request.call(workspace: @workspace, requester: @user, provider: "mock", voice_id: "mock-alto").last
  end

  test "a failed preview gives its share back and can be asked for again" do
    AudioProviders.fetch("other").define_singleton_method(:generate_speech) { |**| raise AudioProviders::TransientError, "Busy" }
    limit(3_000)
    preview, = request
    perform_enqueued_jobs
    assert_equal [ "failed", "Busy", 0 ], [ preview.reload.status, preview.error_message, month[:reserved_micros] ]

    OtherProvider.install
    assert_equal [ preview, true ], request
    perform_enqueued_jobs
    assert_equal [ "succeeded", nil, 2 ], preview.reload.values_at(:status, :error_code, :attempts)
  end

  test "a preview whose worker died fails, and is not paid for twice" do
    preview, = request
    VoicePreview.claim(preview.id)
    travel(20.minutes) { RecoverStalledWorkJob.perform_now }
    assert_equal [ "failed", "stalled" ], preview.reload.values_at(:status, :error_code)
  end

  test "the sample is in the language of the voice" do
    google = AudioProviders::Google.new(api_key: "k", languages: %w[es-ES ja-JP])
    AudioProviders.registry = AudioProviders::Registry.new("google" => google)
    { "es-ES" => "Buenos días.", "ja-JP" => "Good morning." }.each do |language, start|
      preview, = request(provider: "google", voice_id: "#{language}-Chirp3-HD-Kore")
      assert preview.text.start_with?(start)
    end
  end

  test "unknown voices and long texts are refused" do
    assert_refused("unknown_provider") { request(provider: "nobody") }
    assert_refused("unknown_voice") { request(voice_id: "nobody") }
    assert_refused("text_too_long") { request(text: "x" * 301) }
    assert_equal 0, VoicePreview.count
  end

  private

  def request(provider: "other", voice_id: "other-1", **) = VoicePreviews::Request.call(workspace: @workspace, requester: @user, provider:, voice_id:, **)
  def limit(micros) = @workspace.update!(monthly_limit_micros: micros)
  def month = Usage::Limit.new(@workspace.id).to_h
  def assert_refused(code, &) = assert_equal(code, assert_raises(DomainError, &).code)
end
