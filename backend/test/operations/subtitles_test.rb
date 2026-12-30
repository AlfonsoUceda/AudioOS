require "test_helper"

class SubtitlesTest < ActiveSupport::TestCase
  Item = Renders::Arrangement::Item

  test "both formats number, time and escape their subtitles" do
    items = [ item("a", "Fish & <chips>"), item("b", "Later") ]
    times = { "a" => [ 0, 1_500 ], "b" => [ 3_661_007, 3_662_000 ] }
    subtitles = Renders::Subtitles.new(items, times)

    assert_equal <<~SRT, subtitles.srt
      1
      00:00:00,000 --> 00:00:01,500
      Fish & <chips>

      2
      01:01:01,007 --> 01:01:02,000
      Later
    SRT
    assert_equal <<~VTT, subtitles.vtt
      WEBVTT

      00:00:00.000 --> 00:00:01.500
      Fish &amp; &lt;chips&gt;

      01:01:01.007 --> 01:01:02.000
      Later
    VTT
  end

  test "a long segment becomes several subtitles that fill its time and keep every word" do
    text = "Yes. No. The harbour opens at six in the morning, and the first ferry leaves for the islands half an hour later. " \
           "Tickets are free on Sunday.\n\nBring your own lunch, because the café on the pier is closed until the end of the season!"
    cues = cues(text, 1_000, 21_000)

    assert_operator cues.size, :>, 2
    assert_equal text.squish, cues.flat_map { _1[:lines] }.join(" ")
    assert(cues.all? { _1[:lines].size <= 2 && _1[:lines].all? { |line| line.length <= 42 } })
    assert_equal [ 1_000, 21_000 ], [ cues.first[:from], cues.last[:to] ]
    cues.each_cons(2) { |one, two| assert_equal one[:to], two[:from] }
  end

  test "text without spaces is divided too" do
    cues = cues("港" * 100, 0, 10_000)
    assert_equal "港" * 100, cues.flat_map { _1[:lines] }.join
    assert(cues.flat_map { _1[:lines] }.all? { _1.length <= 42 })
  end

  test "subtitles of several tracks are in order of time" do
    items = [ item("a", "First"), item("b", "Third"), item("c", "Second") ]
    srt = Renders::Subtitles.new(items, { "a" => [ 0, 10 ], "b" => [ 20, 30 ], "c" => [ 5, 30 ] }).srt
    assert_equal %w[First Second Third], srt.scan(/^[A-Z]\w+$/)
  end

  private

  def item(id, text) = Item.new(spoken: true, segment_id: id, track_id: "t", track_name: "Voice", duck_db: 0, text:, asset: nil,
                                 effects: [], pause_ms: nil, outdated: false)

  def cues(text, *times)
    Renders::Subtitles.new([ item("a", text) ], { "a" => times }).srt.split("\n\n").map do |block|
      _, period, *lines = block.lines(chomp: true)
      from, to = period.split(" --> ").map { |time| time.scan(/\d+/).map(&:to_i).then { |h, m, s, ms| ((h * 60 + m) * 60 + s) * 1000 + ms } }
      { from:, to:, lines: }
    end
  end
end
