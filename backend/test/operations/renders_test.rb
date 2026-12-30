require "test_helper"

class RendersTest < ActiveSupport::TestCase
  setup do
    build_project(text: "One two three")
    @second = add_segment("Four five")
  end

  test "segments follow each other with the chosen gap" do
    first, second = [ @segment, @second ].map { generate(_1).asset }
    render = export(gap_ms: 500)
    asset = render.asset

    assert_in_delta first.duration_ms + 500 + second.duration_ms, asset.duration_ms, 2
    assert_equal [ "render", "audio/wav", "pcm_s24le", 48_000, 2 ],
                 asset.values_at(:kind, :mime_type, :codec, :sample_rate, :channels)
    assert_equal "radio-spot-r#{render.project_revision.number}.wav", asset.blob.filename.to_s

    mix = samples(asset)
    start = first.duration_ms * 24
    assert_operator loudness_db(mix[(start + 500)...(start + 11_500)]), :<, -90
    assert_in_delta loudness_db(samples(first)), loudness_db(mix[0...start]), 0.1
    assert_in_delta loudness_db(samples(second)), loudness_db(mix[(start + 12_000)..]), 0.1
  end

  test "tracks start together and are added without lowering either" do
    music = Tracks::Create.call(project: @project, author: @user, name: "Music")
    bed = add_segment("One two three", track: music)
    [ @segment, @second, bed ].each { generate(_1) }
    voice_ms = @segment.reload.current_generation.asset.duration_ms
    mix = samples(export.asset)

    # The same words with the same voice are the same tone, so together they are 6 dB louder.
    alone = samples(@segment.current_generation.asset)
    assert_in_delta loudness_db(alone) + 6.02, loudness_db(mix[0...(voice_ms * 24)]), 0.1
  end

  test "effects are applied, from the original takes" do
    [ @segment, @second ].each { generate(_1) }
    dry = export
    Segments::SetEffects.call(segment: @segment, author: @user, effects: [ { "type" => "speed", "params" => { "factor" => 2 } } ])
    wet = export

    assert_not_equal dry, wet
    assert_equal 0, ProcessedTake.where(status: "succeeded").count
    half = @segment.reload.current_generation.asset.duration_ms / 2
    assert_in_delta dry.asset.duration_ms - half, wet.asset.duration_ms, 60
    assert_no_difference(-> { ProjectRevision.count }) { export(format: "flac") }
  end

  test "a track's effects follow those of each segment, and leave other tracks alone" do
    music = Tracks::Create.call(project: @project, author: @user, name: "Music")
    bed = add_segment("One two three", track: music)
    [ @segment, @second, bed ].each { generate(_1) }
    double = [ { "type" => "speed", "params" => { "factor" => 2 } } ]
    Segments::SetEffects.call(segment: @segment, author: @user, effects: double)
    Tracks::SetEffects.call(track: @track, author: @user, effects: double + [ { "type" => "gain" } ])
    arrangement = Renders::Arrangement.new(@project.revisions.order(:number).last)

    assert_equal [ [ %w[speed speed gain], %w[speed gain] ], [ [] ] ],
                 arrangement.tracks.map { |items| items.map { _1.effects.pluck("type") } }
    Tracks::Discard.call(track: music, author: @user)
    first, second = [ @segment, @second ].map { _1.reload.current_generation.asset.duration_ms }
    assert_in_delta first / 4 + second / 2, export(gap_ms: 0).asset.duration_ms, 120
    assert_in_delta first / 4 + second / 2, Renders::Arrangement.new(@project.revisions.order(:number).last).duration_ms(gap_ms: 0), 2
  end

  test "loudness is brought to the target and peaks stay under the limit" do
    [ @segment, @second ].each { generate(_1) }
    asset = export(loudness_lufs: -16).asset
    log = asset.blob.open { |file| AudioProcessing::Ffmpeg.run("-i", file.path, "-af", "loudnorm=print_format=json", "-f", "null", "-") }
    assert_in_delta(-16, log[/"input_i" : "([^"]+)"/, 1].to_f, 0.5)

    Segments::SetEffects.call(segment: @segment, author: @user, effects: [ { "type" => "gain", "params" => { "db" => 20 } } ])
    assert_operator samples(export.asset, rate: 48_000).map(&:abs).max, :<=, 0.9
  end

  test "every format is written" do
    [ @segment, @second ].each { generate(_1) }
    { "mp3" => [ "audio/mpeg", "mp3" ], "flac" => [ "audio/flac", "flac" ] }.each do |format, expected|
      assert_equal expected, export(format:).asset.values_at(:mime_type, :codec)
    end
  end

  test "separate tracks are as long as the mix and add up to it" do
    music = Tracks::Create.call(project: @project, author: @user, name: "Música: a/b")
    bed = add_segment("One two three four five six seven", track: music)
    [ @segment, @second, bed ].each { generate(_1) }
    mix = export(loudness_lufs: -30).asset
    asset = export(files: "tracks", loudness_lufs: -30).asset

    assert_equal [ "application/zip", "pcm_s24le", 48_000, 2, mix.duration_ms ],
                 asset.values_at(:mime_type, :codec, :sample_rate, :channels, :duration_ms)
    assert_match(/\Aradio-spot-r\d+\.zip\z/, asset.blob.filename.to_s)
    unzip(asset) do |files|
      assert_equal [ "01 Voice.srt", "01 Voice.vtt", "01 Voice.wav", "02 Música a b.srt", "02 Música a b.vtt", "02 Música a b.wav" ], files.keys
      voice, bed = files.values_at("01 Voice.wav", "02 Música a b.wav").map { file_samples(_1) }
      whole = samples(mix, rate: 48_000)
      assert_equal [ whole.size ] * 2, [ voice.size, bed.size ]
      assert_operator whole.each_index.map { (whole[_1] - voice[_1] - bed[_1]).abs }.max, :<, 1e-5
      assert_equal "1\n00:00:00,000 --> #{srt_time(@segment)}\nOne two three\n", File.read(files["01 Voice.srt"]).split("\n\n").first + "\n"
      assert_equal 1, File.read(files["02 Música a b.srt"]).scan("-->").size
    end
  end

  test "separate segments are the takes without the silence between them" do
    [ @segment, @second ].each { generate(_1) }
    asset = export(files: "segments", format: "flac").asset

    unzip(asset) do |files|
      assert_equal [ "01 Voice/01 One two three.flac", "01 Voice/02 Four five.flac" ], files.keys
      files.values.zip([ @segment, @second ]).each do |path, segment|
        take = samples(segment.reload.current_generation.asset, rate: 48_000)
        assert_in_delta take.size, file_samples(path).size, 2
        assert_in_delta loudness_db(take), loudness_db(file_samples(path)), 0.1
      end
    end
  end

  test "segment times follow the audio in the mix, after effects" do
    Segments::SetEffects.call(segment: @segment, author: @user, effects: [ { "type" => "speed", "params" => { "factor" => 1.5 } } ])
    [ @segment, @second ].each { generate(_1) }
    render = export(gap_ms: 777)
    first, second = render.segment_times.values_at(@segment.id, @second.id)

    assert_equal [ 0, 777, render.asset.duration_ms ], [ first[0], second[0] - first[1], second[1] ]
    mix = samples(render.asset, rate: 48_000)
    assert_operator loudness_db(mix[(first[1] * 48 + 480)...(second[0] * 48 - 480)]), :<, -90
    assert_operator loudness_db(mix[(second[0] * 48)..]), :>, -60
  end

  test "exports queued before separate files existed still run" do
    [ @segment, @second ].each { generate(_1) }
    render = request.render
    Render.where(id: render.id).update_all(settings: { format: "wav", gap_ms: 250, loudness_lufs: nil })
    Renders::Execute.call(render.id)
    assert_equal "audio/wav", render.reload.asset.mime_type
  end

  test "the file says where it comes from" do
    takes = [ @segment, @second ].map { generate(_1) }
    asset = export.asset

    assert_equal takes.map(&:asset_id), asset.provenance["source_asset_ids"]
    assert asset.provenance["synthetic"]
    assert_equal [ { "terms" => "Synthetic test tones. No usage restrictions." } ], asset.licensing["sources"]
  end

  test "asking again for the same export returns it, and later edits do not change it" do
    [ @segment, @second ].each { generate(_1) }
    first = request
    assert_not first.replayed
    assert_enqueued_jobs(0) { clear_enqueued_jobs; assert request.replayed }
    Segments::Discard.call(segment: @second, author: @user)
    Renders::Execute.call(first.render.id)

    revision = first.render.project_revision
    assert_equal 2, first.render.reload.asset.provenance["source_asset_ids"].size
    assert_equal first.render, request(revision_number: revision.number).render
    assert_not_equal first.render, request.render
  end

  test "incomplete projects are refused, and outdated audio needs consent" do
    empty = Projects::Create.call(workspace: @workspace, author: @user, name: "Empty")
    assert_refused("nothing_to_render") { Renders::Request.call(project: empty, requester: @user) }
    generate
    assert_refused("audio_missing") { request }
    generate(@second)
    Segments::Update.call(segment: @second, author: @user, attributes: { text: "Changed" })
    assert_refused("audio_outdated") { request }
    assert_not request(include_outdated: true).replayed
  end

  test "invalid settings and projects that are too long are refused" do
    [ @segment, @second ].each { generate(_1) }
    [ { format: "exe" }, { gap_ms: -1 }, { gap_ms: "5" }, { files: "all" }, { loudness_lufs: 0 }, { gap_ms: nil } ].each do |settings|
      assert_refused("invalid_settings") { request(settings:) }
    end
    Asset.update_all(duration_ms: 61.minutes.in_milliseconds)
    assert_refused("project_too_long") { request }
    Segments::SetEffects.call(segment: @segment, author: @user, effects: [ { "type" => "speed", "params" => { "factor" => 1.5 } } ])
    assert_not request.replayed
  end

  test "separate files are limited in total" do
    2.times { |index| add_segment("Six", track: Tracks::Create.call(project: @project, author: @user, name: "Track #{index}")) }
    Segment.find_each { generate(_1) }
    Asset.update_all(duration_ms: 40.minutes.in_milliseconds)

    # The longest track is 80 minutes. Together the segments are 160 minutes and the tracks 240.
    assert_not request(settings: { files: "segments" }).replayed
    assert_refused("project_too_long") { request(settings: { files: "tracks" }) }
    assert_not request.replayed
  end

  test "a failed export can be asked for again" do
    [ @segment, @second ].each { generate(_1) }
    render = request.render
    blob = @segment.reload.current_generation.asset.blob
    good = blob.download
    File.binwrite(blob.service.path_for(blob.key), "not audio")
    assert_raises(ActiveStorage::IntegrityError) { blob.open { } }
    Renders::Execute.call(render.id)
    assert_equal [ "failed", "processing_failed" ], render.reload.values_at(:status, :error_code)

    File.binwrite(blob.service.path_for(blob.key), good)
    assert export.succeeded?
  end

  test "stalled exports are repeated" do
    [ @segment, @second ].each { generate(_1) }
    render = request.render
    Render.claim(render.id)
    travel 2.hours do
      assert_enqueued_with(job: Renders::ExecuteJob, args: [ render.id ]) { RecoverStalledWorkJob.perform_now }
    end
  end

  private

  def add_segment(text, track: @track) = Segments::Create.call(track:, author: @user, text:, speaker_id: @speaker.id)
  def request(**) = Renders::Request.call(project: @project.reload, requester: @user, **)

  def export(**settings)
    render = request(settings:).render
    Renders::Execute.call(render.id)
    render.reload
  end

  # Yields the files in a ZIP as { name => path }.
  def unzip(asset)
    Dir.mktmpdir do |directory|
      files = asset.blob.open do |file|
        Zip::File.open(file.path) do |zip|
          zip.each_with_index.to_h do |entry, index|
            path = File.join(directory, index.to_s)
            File.binwrite(path, entry.get_input_stream.read)
            [ entry.name.dup.force_encoding("UTF-8"), path ]
          end
        end
      end
      yield files.sort.to_h
    end
  end

  def srt_time(segment)
    seconds, milliseconds = segment.reload.current_generation.asset.duration_ms.divmod(1000)
    format("00:00:%02d,%03d", seconds, milliseconds)
  end

  def assert_refused(code, &) = assert_equal(code, assert_raises(DomainError, &).code)
end
