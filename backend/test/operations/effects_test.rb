require "test_helper"

class EffectsTest < ActiveSupport::TestCase
  setup { build_project(text: "One two three four five six") }

  test "effects make a new asset and leave the take untouched" do
    source = generate.asset
    before = source.blob.download
    take = apply("type" => "gain", "params" => { "db" => -6 })

    assert take.succeeded?
    assert_equal before, source.reload.blob.download
    assert_not_equal source, take.asset
    assert_in_delta(-6, loudness_db(samples(take.asset)) - loudness_db(samples(source)), 0.2)
    assert_equal [ "processed_speech", source.id, true ],
                 [ take.asset.kind, *take.asset.provenance.values_at("source_asset_id", "synthetic") ]
    assert_equal "current", @segment.reload.audio_status
  end

  test "speed changes the length and pitch does not" do
    source = generate.asset

    assert_in_delta source.duration_ms / 2, apply("type" => "speed", "params" => { "factor" => 2 }).asset.duration_ms, 60
    assert_in_delta source.duration_ms, apply("type" => "pitch", "params" => { "semitones" => -5 }).asset.duration_ms, 60
  end

  test "fades reach silence at both ends" do
    source = samples(generate.asset)
    faded = samples(apply("type" => "fade", "params" => { "in_ms" => 500, "out_ms" => 500 }).asset)

    assert_equal source.size, faded.size
    [ 0...2_400, (source.size - 3_840)...(source.size - 1_440) ].each do |edge|
      assert_operator loudness_db(faded[edge]), :<, loudness_db(source[edge]) - 6
    end
    assert_in_delta loudness_db(source[13_000...20_000]), loudness_db(faded[13_000...20_000]), 0.1
  end

  test "effects run in the order given" do
    generate
    gain = { "type" => "gain", "params" => { "db" => 20 } }
    compressor = { "type" => "compressor", "params" => { "threshold_db" => -30, "ratio" => 10 } }

    assert_operator loudness_db(samples(apply(gain, compressor).asset)), :<,
                    loudness_db(samples(apply(compressor, gain).asset)) - 3
  end

  test "returning to earlier effects reuses the audio" do
    generate
    first = apply("type" => "radio")
    apply({ "type" => "radio" }, { "type" => "gain" })

    assert_no_enqueued_jobs { assert_equal first, set_effects("type" => "radio", "params" => { "amount" => 50 }) }
  end

  test "a new take gets the segment's effects" do
    set_effects("type" => "gain")
    assert_equal 0, ProcessedTake.count

    generate
    assert_equal @segment.reload.current_generation.asset, ProcessedTake.sole.source_asset
  end

  test "an earlier take put back in use gets the segment's present effects" do
    earlier = generate
    generate
    apply("type" => "gain")
    Generations::Select.call(generation: earlier, author: @user)
    perform_enqueued_jobs

    take = ProcessedTake.by_segment([ @segment.reload ])[@segment.id]
    assert_equal [ earlier.asset, "succeeded" ], [ take.source_asset, take.status ]
  end

  test "a track's effects reach its segments, and those that move in or get audio later" do
    generate
    other = Tracks::Create.call(project: @project, author: @user, name: "Phone")
    radio = [ { "type" => "radio" } ]
    Tracks::SetEffects.call(track: other, author: @user, effects: radio)
    assert_equal 0, ProcessedTake.count

    set_effects("type" => "gain")
    Segments::Move.call(segment: @segment, author: @user, position: 1, track_id: other.id)
    assert_equal %w[gain radio], heard.effects.pluck("type")

    later = Segments::Create.call(track: other, author: @user, text: "Later", speaker_id: @speaker.id)
    generate(later)
    assert_equal %w[radio], heard(later).effects.pluck("type")

    Segments::Move.call(segment: @segment, author: @user, position: 1, track_id: @track.id)
    assert_equal %w[gain], heard.effects.pluck("type")
  end

  test "restoring brings back a track's effects and their audio" do
    generate
    effects = [ { "type" => "gain", "params" => { "db" => -6.0 } } ]
    Tracks::SetEffects.call(track: @track, author: @user, effects:)
    wet = @project.revisions.order(:number).last
    assert_equal "track.effects_changed", wet.operation
    take = heard
    Tracks::SetEffects.call(track: @track, author: @user, effects: [])
    assert_nil heard

    dry = @project.revisions.order(:number).last
    change = Revisions::Compare.call(from: dry, to: wet)
    assert_equal({ "effects" => { from: [], to: effects } }, change[:tracks][:changed].sole[:fields])
    assert_empty change[:segments][:changed]
    assert_no_enqueued_jobs { Revisions::Restore.call(revision: wet, author: @user) }
    assert_equal [ effects, take ], [ @track.reload.effects, heard ]
  end

  test "effects are part of revisions" do
    generate
    apply("type" => "gain")
    set_effects
    dry, wet = @project.reload.head_revision_number.then { [ _1, _1 - 1 ] }.map { |number| @project.revisions.find_by!(number:) }

    change = Revisions::Compare.call(from: dry, to: wet)[:segments][:changed].sole
    assert_equal [ "effects" ], change[:fields].keys

    assert_no_enqueued_jobs { Revisions::Restore.call(revision: wet, author: @user) }
    assert_equal [ "gain" ], @segment.reload.effects.pluck("type")
  end

  test "revisions from before effects existed can be compared and restored" do
    old = @project.revisions.order(:number).last
    snapshot = old.snapshot.deep_dup.merge("version" => 1)
    snapshot["tracks"][0].delete("effects")
    snapshot["tracks"][0]["segments"][0].delete("effects")
    ProjectRevision.where(id: old.id).update_all(snapshot:)
    old = ProjectRevision.find(old.id)

    assert_no_difference(-> { ProjectRevision.count }) do
      Projects::Update.call(project: @project, author: @user, attributes: { name: @project.name })
    end
    set_effects("type" => "gain")
    head = @project.revisions.order(:number).last
    assert_equal({ from: [], to: head.snapshot["tracks"][0]["segments"][0]["effects"] },
                 Revisions::Compare.call(from: old, to: head)[:segments][:changed].sole[:fields]["effects"])
    Revisions::Restore.call(revision: old, author: @user)
    assert_equal [], @segment.reload.effects
  end

  test "invalid effects are refused and change nothing" do
    [ "gain", [ "gain" ], [ { "type" => "explode" } ], [ { "type" => "gain", "extra" => 1 } ],
      [ { "type" => "gain", "params" => [] } ], [ { "type" => "gain", "params" => { "volume" => 1 } } ],
      [ { "type" => "gain", "params" => { "db" => "3,anull" } } ], [ { "type" => "gain", "params" => { "db" => 99 } } ],
      [ { "type" => "gain", "params" => { "db" => nil } } ], [ { "type" => "gain" } ] * 2 ].each do |effects|
      error = assert_raises(DomainError, effects.inspect) do
        Segments::SetEffects.call(segment: @segment, author: @user, effects:)
      end
      assert_equal "invalid_effects", error.code
    end
    assert_equal [], @segment.reload.effects
  end

  test "a failure is recorded, leaves no file behind and can be tried again" do
    generate
    take = set_effects("type" => "gain")
    failing(AudioProcessing::Ffmpeg, :run, AudioProcessing::ProcessingFailed) { Effects::Process.call(take.id) }
    assert_equal [ "failed", "processing_failed" ], take.reload.values_at(:status, :error_code)
    assert_equal 1, ActiveStorage::Blob.count

    assert_equal "succeeded", apply("type" => "gain").status
  end

  test "work left by a dead worker is repeated, but not forever" do
    generate
    take = set_effects("type" => "gain")
    ProcessedTake.claim(take.id)
    assert_nil ProcessedTake.claim(take.id)

    travel 2.hours do
      assert_enqueued_with(job: Effects::ProcessJob, args: [ take.id ]) { ProcessedTake.recover_stalled }
      assert take.reload.queued?
    end
    take.update!(status: "processing", attempts: BackgroundWork::MAX_ATTEMPTS, started_at: 2.hours.ago)
    ProcessedTake.recover_stalled
    assert_equal [ "failed", "stalled" ], take.reload.values_at(:status, :error_code)
  end

  private

  def heard(segment = @segment) = ProcessedTake.by_segment([ Segment.find(segment.id) ])[segment.id]

  # Returns the processed take, or nil if the segment has no audio or no effects.
  def set_effects(*effects)
    segment = Segments::SetEffects.call(segment: @segment, author: @user, effects:)
    ProcessedTake.by_segment([ segment ])[segment.id]
  end

  def apply(*effects) = set_effects(*effects).tap { Effects::Process.call(_1.id) }.reload

  def failing(object, method, error)
    original = object.method(method)
    object.define_singleton_method(method) { |*, **| raise error }
    yield
  ensure
    object.define_singleton_method(method, original)
  end
end
