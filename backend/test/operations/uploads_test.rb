require "test_helper"

class UploadsTest < ActiveSupport::TestCase
  setup do
    build_project(text: "One two three")
    @music = Tracks::Create.call(project: @project, author: @user, name: "Music")
  end

  test "keeps the original file with what it measured, not what the name says" do
    asset = upload(tone(seconds: 3, extension: "mp3"), filename: "C:\\beds\\Sunny day.wav", terms: "Epidemic, client licence")

    assert_equal [ "uploaded_audio", "audio/mpeg", "mp3", 44_100, 2 ], asset.values_at(:kind, :mime_type, :codec, :sample_rate, :channels)
    assert_in_delta 3000, asset.duration_ms, 60
    assert_equal [ "Sunny day.mp3", "Sunny day" ], [ asset.blob.filename.to_s, asset.provenance["filename"] ]
    assert_equal({ "terms" => "Epidemic, client licence" }, asset.licensing)
  end

  test "reads every format it offers" do
    { "wav" => "audio/wav", "flac" => "audio/flac", "ogg" => "audio/ogg", "m4a" => "audio/mp4" }.each do |extension, type|
      assert_equal type, upload(tone(extension:)).mime_type
    end
  end

  test "refuses what is not audio, and files that could make FFmpeg open others" do
    secret = tone
    playlists = { "a.wav" => "ffconcat version 1.0\nfile '#{File.basename(secret)}'\n", "b.mp3" => "not audio",
                  "c.m3u8" => "#EXTM3U\n#EXTINF:1,\n#{secret}\n#EXT-X-ENDLIST\n", "d.wav" => "" }
    playlists.each do |name, content|
      path = File.join(directory, name)
      File.write(path, content)
      assert_refused("invalid_audio") { upload(path) }
    end
    assert_refused("invalid_audio") { upload(tone(channels: 6)) }
    assert_equal 0, Asset.count + ActiveStorage::Blob.count
  end

  test "refuses files that are too long or too large" do
    stub_const(Assets::Upload, :MAX_DURATION, 2.seconds) { assert_refused("audio_too_long") { upload(tone(seconds: 3)) } }
    stub_const(Assets::Upload, :MAX_BYTES, 1000) { assert_refused("file_too_large") { upload(tone) } }
  end

  test "a segment can play an upload, named after its file, and nothing is generated for it" do
    clip = add_clip(upload(tone, filename: "Rain.wav"))

    assert_equal [ "audio", "Rain", "current" ], [ clip.kind, clip.text, clip.audio_status ]
    assert_refused("not_speech") { request_generation(clip) }
    assert_refused("not_speech") { Segments::Update.call(segment: clip, author: @user, attributes: { speaker_id: @speaker.id }) }
    assert_refused("not_speech") { add_clip(clip.uploaded_asset, speaker_id: @speaker.id) }
    assert_equal "Storm", Segments::Update.call(segment: clip, author: @user, attributes: { text: "Storm" }).text
  end

  test "only uploads of the same workspace can be used" do
    other = Assets::Upload.call(workspace: create_workspace, user: @user, path: tone, filename: "a.wav")
    speech = generate.asset
    [ other.id, speech.id, "nonsense" ].each do |asset_id|
      assert_refused("asset_not_found") { Segments::Create.call(track: @music, author: @user, asset_id:) }
    end
  end

  test "revisions bring an upload back, and read snapshots from before there were any" do
    clip = add_clip(upload(tone))
    number = @project.reload.head_revision_number
    Segments::Discard.call(segment: clip, author: @user)
    Revisions::Restore.call(revision: @project.revisions.find_by!(number:), author: @user)
    assert_equal [ clip ], @music.segments.reload.to_a

    old = @project.revisions.find_by!(number: number - 1)
    snapshot = old.snapshot.deep_dup.merge("version" => 3)
    snapshot["tracks"].each { |track| track["segments"].each { _1.delete("uploaded_asset_id") } }
    ProjectRevision.where(id: old.id).update_all(snapshot:)
    assert_equal [ clip.id ], Revisions::Compare.call(from: @project.revisions.find_by!(number:), to: old.reload).dig(:segments, :removed).pluck(:id)
    Revisions::Restore.call(revision: old, author: @user)
    assert_empty @music.segments.reload
  end

  test "trimming keeps the chosen part, and comes before a fade that was added first" do
    clip = add_clip(upload(tone(seconds: 4)))
    Segments::SetEffects.call(segment: clip, author: @user, effects: [
      { "type" => "fade", "params" => { "in_ms" => 0, "out_ms" => 500 } }, { "type" => "trim", "params" => { "start_s" => 1, "length_s" => 2 } }
    ])
    assert_equal %w[trim fade], clip.reload.effects.pluck("type")
    perform_enqueued_jobs
    heard = ProcessedTake.sole.asset

    assert_in_delta 2000, heard.duration_ms, 2
    audio = samples(heard)
    assert_operator loudness_db(audio.last(1200)), :<, loudness_db(audio.first(1200)) - 15
    assert_in_delta 2000, AudioProcessing::Effects.duration_ms(4000, clip.effects), 1
    assert_in_delta 3000, AudioProcessing::Effects.duration_ms(4000, [ effect("trim", "start_s" => 1) ]), 1
    travel(1.year) { assert_empty Assets::Cleanup.preview }
  end

  test "a track's effects apply to an upload as soon as it is added" do
    Tracks::SetEffects.call(track: @music, author: @user, effects: [ { "type" => "gain" } ])
    add_clip(upload(tone))
    perform_enqueued_jobs
    assert ProcessedTake.sole.succeeded?
  end

  test "an export mixes uploads with speech, and has subtitles only for the speech" do
    speech = generate.asset
    add_clip(upload(tone(seconds: 5), terms: "Bought by the client"))
    render = export
    assert_in_delta 5000, render.asset.duration_ms, 2
    assert_equal [ @segment.id ], render.segment_times.keys
    assert_includes render.asset.licensing["sources"], { "terms" => "Bought by the client" }
    assert_equal 1, Renders::Subtitles.call(render, format: "srt").scan("-->").size
    assert_operator loudness_db(samples(render.asset).last(24_000)), :>, -40
    assert_operator speech.duration_ms, :<, 4000

    names = export(files: "tracks").asset.blob.open { |file| Zip::File.open(file.path) { |zip| zip.map(&:name) } }
    assert_equal [ "01 Voice.srt", "01 Voice.vtt", "01 Voice.wav", "02 Music.wav" ], names.sort
  end

  test "a project without speech has no subtitles" do
    Tracks::Discard.call(track: @track, author: @user)
    add_clip(upload(tone))
    render = export
    assert_not Api::V1::Presenter.render(render)[:has_subtitles]
    assert_refused("subtitles_unavailable") { Renders::Subtitles.call(render, format: "srt") }
  end

  private

  def directory = @directory ||= Dir.mktmpdir
  teardown { FileUtils.rm_rf(@directory) if @directory }

  def tone(seconds: 1, extension: "wav", channels: 2)
    File.join(directory, "#{SecureRandom.hex(4)}.#{extension}").tap do |path|
      AudioProcessing::Ffmpeg.run("-f", "lavfi", "-i", "sine=frequency=330:duration=#{seconds}", "-ar", 44_100, "-ac", channels, path)
    end
  end

  def effect(type, params = {}) = { "type" => type, "params" => { "start_s" => 0.0, "length_s" => 0.0 }.merge(params) }
  def upload(path, filename: File.basename(path), **) = Assets::Upload.call(workspace: @workspace, user: @user, path:, filename:, **)
  def add_clip(asset, **) = Segments::Create.call(track: @music, author: @user, asset_id: asset.id, **)

  def export(**settings)
    render = Renders::Request.call(project: @project.reload, requester: @user, settings:).render
    Renders::Execute.call(render.id)
    render.reload
  end

  def stub_const(owner, name, value)
    was = owner.const_get(name)
    silence_warnings { owner.const_set(name, value) }
    yield
  ensure
    silence_warnings { owner.const_set(name, was) }
  end

  def assert_refused(code, &) = assert_equal(code, assert_raises(DomainError, &).code)
end
