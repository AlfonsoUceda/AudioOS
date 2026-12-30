require "test_helper"

class CleanupTest < ActiveSupport::TestCase
  setup do
    build_project(text: "One two")
    @speech = generate.asset
    @was = ENV["AUDIO_CLEANUP"]
    ENV["AUDIO_CLEANUP"] = "on"
  end
  teardown { ENV["AUDIO_CLEANUP"] = @was }

  test "is off by default, and the preview changes nothing" do
    unused = processed("gain")
    use
    ENV.delete("AUDIO_CLEANUP")

    travel 31.days do
      assert_equal [ unused.id ], Assets::Cleanup.preview.map(&:id)
      assert_raises(DomainError) { Assets::Cleanup.call }
      Assets::CleanupJob.perform_now
    end
    assert unused.reload.asset.blob.service.exist?(unused.asset.blob.key)
  end

  test "deletes the record and file of unused audio, and never the speech" do
    unused = processed("gain")
    used = processed("radio")
    blob = unused.asset.blob

    travel(29.days) { assert_empty Assets::Cleanup.call }
    travel(31.days) do
      assert_equal [ unused.id ], Assets::Cleanup.preview.map(&:id)
      assert_equal [ unused.id ], Assets::Cleanup.call.map(&:id)
      assert_empty Assets::Cleanup.call
    end
    assert_equal [ used ], ProcessedTake.all.to_a
    assert_equal [ @speech.id, used.asset_id ].sort, Asset.ids.sort
    assert_not blob.service.exist?(blob.key)
    [ @speech, used.asset ].each { assert _1.blob.service.exist?(_1.blob.key) }
  end

  test "audio with a track's effects is in use" do
    Tracks::SetEffects.call(track: @track, author: @user, effects: [ { "type" => "gain" } ])
    perform_enqueued_jobs
    travel(1.year) { assert_empty Assets::Cleanup.call }
  end

  test "restoring makes deleted audio again" do
    processed("gain")
    wet = @project.revisions.order(:number).last
    use
    travel 31.days do
      assert_equal 1, Assets::Cleanup.call.size
      Revisions::Restore.call(revision: wet, author: @user)
      perform_enqueued_jobs
      assert ProcessedTake.sole.succeeded?
    end
  end

  test "audio that comes back into use while the cleanup runs is kept" do
    take = processed("gain")
    use
    travel 31.days do
      source = Assets::Cleanup::ProcessedTakes
      stale = source.old.find(take.id)
      use("gain")
      assert_nil Assets::Cleanup.send(:delete, source, stale)
      use
      assert_empty Assets::Cleanup.call # Asked for today, so its age starts again.
    end
    assert take.reload.succeeded?
  end

  test "work that was deleted a moment ago is made again" do
    take = processed("gain")
    find = ProcessedTake.method(:create_or_find_by!)
    ProcessedTake.define_singleton_method(:create_or_find_by!) do |*args, **key, &block|
      singleton_class.remove_method(:create_or_find_by!)
      find.call(*args, **key, &block).tap { ProcessedTake.where(id: take.id).delete_all }
    end
    use("gain")
    assert_not_equal take, ProcessedTake.sole
    assert ProcessedTake.sole.queued?
  end

  test "old exports go, except the latest and those a workflow delivered" do
    delivered = start_workflow([ export_step(format: "flac") ])
    work_through
    delivered = Render.find(delivered.reload.steps.first.output["render_id"])
    old, latest = %w[wav mp3].map { |format| export(format).tap { travel 1.minute } }
    file = old.asset.blob

    travel(89.days) { assert_empty Assets::Cleanup.call }
    travel(91.days) { assert_equal [ [ "render", old.id, file.filename.to_s ] ], Assets::Cleanup.call.map { [ _1.kind, _1.id, _1.filename ] } }
    assert_equal [ delivered, latest ].map(&:id).sort, Render.ids.sort
    assert_not file.service.exist?(file.key)
  end

  test "work that failed or never finished" do
    processed("gain").then { |take| use && take }
    failed = processed("speed")
    running = processed("radio")
    use
    [ failed, running ].zip(%w[failed queued]) { |take, status| ProcessedTake.where(id: take.id).update_all(status:, asset_id: nil) }

    travel(31.days) { Assets::Cleanup.call }
    assert_equal [ running ], ProcessedTake.all.to_a
  end

  private

  def use(*types)
    Segments::SetEffects.call(segment: @segment, author: @user, effects: types.map { { "type" => _1 } })
  end

  def processed(type)
    use(type)
    perform_enqueued_jobs
    ProcessedTake.order(:created_at).last
  end

  def export(format)
    render = Renders::Request.call(project: @project.reload, requester: @user, settings: { format: }).render
    Renders::Execute.call(render.id)
    render.reload
  end
end
