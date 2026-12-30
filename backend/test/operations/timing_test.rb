require "test_helper"

class TimingTest < ActiveSupport::TestCase
  setup do
    build_project(text: "One two three")
    @second = Segments::Create.call(track: @track, author: @user, text: "Four five", speaker_id: @speaker.id)
    @music = Tracks::Create.call(project: @project, author: @user, name: "Music")
  end

  test "a pause replaces the gap, and on the first segment says when the track starts" do
    first, second = [ @segment, @second ].map { generate(_1).asset.duration_ms }
    pause(@segment, 1_250)
    pause(@second, 0)
    render = export(gap_ms: 500)

    assert_in_delta 1_250, render.segment_times[@segment.id][0], 1
    assert_in_delta 1_250 + first, render.segment_times[@second.id][0], 1
    assert_in_delta 1_250 + first + second, render.asset.duration_ms, 2
    assert_in_delta render.asset.duration_ms, arrangement.duration_ms(gap_ms: 500), 2
    mix = samples(render.asset)
    assert_operator loudness_db(mix[0...(1_240 * 24)]), :<, -90
    assert_operator loudness_db(mix[(1_260 * 24)...(1_400 * 24)]), :>, -40

    pause(@second, nil)
    assert_in_delta 1_750 + first, export(gap_ms: 500).segment_times[@second.id][0], 1
  end

  test "pauses outside the range are refused" do
    [ -1, 3_600_001, "soon", 1.5 ].each { |value| assert_raises(ActiveRecord::RecordInvalid) { pause(@segment, value) } }
    [ -1, 41 ].each { |value| assert_raises(ActiveRecord::RecordInvalid) { duck(value) } }
  end

  test "music is lowered while the voice sounds, and comes back" do
    [ @segment, @second ].each { generate(_1) }
    pause(@segment, 1_000)
    add_music(seconds: 9)
    duck(12)
    plain = export(files: "mix")
    parts = export(files: "tracks").asset.blob.open do |file|
      Zip::File.open(file.path) do |zip|
        path = File.join(Dir.mktmpdir, "music.wav")
        File.binwrite(path, zip.read("02 Music.wav"))
        file_samples(path, rate: 1_000)
      end
    end
    voice = plain.segment_times.values_at(@segment.id, @second.id)
    full = loudness_db(parts[0...650])

    # One gap of a quarter of a second is too short for the music to come back.
    lowered = parts[voice[0][0]...voice[1][1]]
    assert_in_delta full - 12, loudness_db(lowered), 0.2
    assert_in_delta full - 12, loudness_db(parts[(voice[0][1] + 50)...(voice[1][0] - 50)]), 0.3
    assert_in_delta full, loudness_db(parts[(voice[1][1] + 650)...8_900]), 0.2
    assert_in_delta 9_000, parts.size, 2
  end

  test "nothing is lowered when no other track sounds, or when all are lowered" do
    generate(@segment)
    Segments::Discard.call(segment: @second, author: @user)
    add_music(seconds: 3)
    before = samples(export.asset)
    [ @track, @music ].each { |track| Tracks::Update.call(track:, author: @user, attributes: { duck_db: 12 }) }
    assert_equal before, samples(export.asset)
  end

  # The studio's preview must give the same numbers: see frontend/src/studio/ducking.test.ts.
  test "the volume follows where others sound" do
    points = AudioProcessing::Ducking.points([ [ 5_000, 6_000 ], [ 100, 1_000 ], [ 1_800, 2_000 ] ], 20)
    assert_equal [ [ -200, 1.0 ], [ 100, 0.1 ], [ 2_000, 0.1 ], [ 2_600, 1.0 ],
                   [ 4_700, 1.0 ], [ 5_000, 0.1 ], [ 6_000, 0.1 ], [ 6_600, 1.0 ] ], points
  end

  test "revisions keep timing, and read snapshots from before there was any" do
    old = @project.reload.revisions.order(:number).last
    pause(@second, 700)
    duck(9)
    timed = @project.reload.head_revision_number
    snapshot = old.snapshot.deep_dup.merge("version" => 4)
    snapshot["tracks"].each { |track| track.delete("duck_db"); track["segments"].each { _1.delete("pause_before_ms") } }
    ProjectRevision.where(id: old.id).update_all(snapshot:)

    changes = Revisions::Compare.call(from: old.reload, to: @project.revisions.find_by!(number: timed))
    assert_equal [ { "pause_before_ms" => { from: nil, to: 700 } } ], changes[:segments][:changed].pluck(:fields)
    assert_equal [ { "duck_db" => { from: 0, to: 9 } } ], changes[:tracks][:changed].pluck(:fields)
    Revisions::Restore.call(revision: old, author: @user)
    assert_equal [ nil, 0 ], [ @second.reload.pause_before_ms, @music.reload.duck_db ]
    Revisions::Restore.call(revision: @project.revisions.find_by!(number: timed), author: @user)
    assert_equal [ 700, 9 ], [ @second.reload.pause_before_ms, @music.reload.duck_db ]
  end

  private

  def pause(segment, pause_before_ms) = Segments::Update.call(segment:, author: @user, attributes: { pause_before_ms: })
  def duck(duck_db) = Tracks::Update.call(track: @music, author: @user, attributes: { duck_db: })
  def arrangement = Renders::Arrangement.new(@project.revisions.order(:number).last)

  def add_music(seconds:)
    Dir.mktmpdir do |directory|
      path = File.join(directory, "bed.wav")
      AudioProcessing::Ffmpeg.run("-f", "lavfi", "-i", "sine=frequency=100:duration=#{seconds}", "-ar", 48_000, path)
      asset = Assets::Upload.call(workspace: @workspace, user: @user, path:, filename: "bed.wav")
      Segments::Create.call(track: @music, author: @user, asset_id: asset.id)
    end
  end

  def export(**settings)
    render = Renders::Request.call(project: @project.reload, requester: @user, settings:).render
    Renders::Execute.call(render.id)
    render.reload
  end
end
