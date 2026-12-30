require "test_helper"

class UsageTest < ActiveSupport::TestCase
  setup do
    build_project
    OtherProvider.install
    Speakers::MapVoice.call(speaker: @speaker, provider: "other", voice_id: "other-1")
  end

  test "each provider call is recorded once with its cost" do
    generation = generate(provider: "other")
    Generations::Execute.call(generation.id)
    record = UsageRecord.sole

    assert_equal [ @workspace.id, @project.id, generation.id, 1, "other", "other-tts", 21, 630, "USD" ],
                 record.values_at(:workspace_id, :project_id, :generation_id, :attempt, :provider, :model,
                                  :characters, :cost_micros, :cost_currency)
    assert_raises(ActiveRecord::ReadOnlyRecord) { record.update!(cost_micros: 0) }
  end

  test "failed calls are not recorded, but charged audio that could not be used is" do
    ScriptedProvider.install { |call| raise AudioProviders::TransientError, "Busy" if call == 1 }
    generation = request_generation
    2.times { perform_enqueued_jobs }
    assert generation.reload.succeeded?
    assert_equal [ 2 ], UsageRecord.pluck(:attempt)

    ScriptedProvider.install do
      Generation.where(status: "processing").update_all(started_at: 1.hour.ago)
      Generations::FailStalled.call
    end
    assert_equal "stalled", generate.error_code
    assert_equal 2, UsageRecord.count
  end

  test "the report totals each provider, keeps unknown costs apart and respects the dates" do
    2.times { generate(provider: "other") }
    generate
    unpriced = OtherProvider.new
    def unpriced.generate_speech(**) = super.with(cost_micros: nil, cost_currency: nil)
    AudioProviders.registry = AudioProviders::Registry.new("other" => unpriced)
    generate
    travel(40.days) { generate }

    today = Time.now.utc.to_date
    rows = Usage::Report.call(workspace: @workspace, from: today, to: today)
    assert_equal [ [ "mock", 1, 21, 0, "USD" ], [ "other", 1, 21, nil, nil ], [ "other", 2, 42, 1_260, "USD" ] ],
                 rows.map { [ _1.provider, _1.calls, _1.characters, _1.cost_micros, _1.cost_currency ] }
    assert_equal [ "Radio spot" ], rows.map(&:project_name).uniq
    assert_empty Usage::Report.call(workspace: @workspace, from: today - 9, to: today - 1)
  end
end
