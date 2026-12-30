require "test_helper"

class PronunciationsTest < ActiveSupport::TestCase
  setup { build_project(text: "Uceda drives a SEAT to Uceda-Norte.") }

  test "whole words are replaced once, the longest first, and capitals count" do
    add("Uceda", "oo-THEH-dah")
    add("Uceda-Norte", "Uceda North")
    add("SEAT", "SEH-aht")
    { "Uceda drives a SEAT to Uceda-Norte." => "oo-THEH-dah drives a SEH-aht to Uceda North.",
      "Take a seat, Ucedas, Úceda, uceda." => "Take a seat, Ucedas, Úceda, uceda.",
      "«Uceda»" => "«oo-THEH-dah»" }.each { |text, said| assert_equal said, apply(text) }
    add("C++ (new)", "see plus plus")
    assert_equal "see plus plus!", apply("C++ (new)!")
  end

  test "the provider gets the corrected text, and everything else keeps the written one" do
    add("Uceda", "oo-THEH-dah")
    said = nil
    OtherProvider.install
    Speakers::MapVoice.call(speaker: @speaker, provider: "other", voice_id: "other-1")
    AudioProviders.fetch("other").define_singleton_method(:generate_speech) { |text:, **rest| super(text: said = text, **rest) }
    take = generate(provider: "other")

    assert_equal "oo-THEH-dah drives a SEAT to oo-THEH-dah-Norte.", said
    assert_equal [ said, @segment.text ], [ take.spoken_text, take.text ]
    assert_equal [ "current", take ], [ @segment.reload.audio_status, @segment.current_generation ]
    # What is paid for is what the provider got.
    assert_equal [ said.length, said.length * 30 ], UsageRecord.sole.values_at(:characters, :cost_micros)
    assert_equal said.length * 30, take.max_cost_micros
  end

  test "a new pronunciation leaves existing audio in use, and generating again applies it" do
    before = generate
    assert_nil before.spoken_text
    add("SEAT", "SEH-aht")
    assert_equal "current", @segment.reload.audio_status
    assert_equal generate, @segment.reload.current_generation
    assert_not_equal before, @segment.current_generation
  end

  test "an entry must say something, once per word, and stays in its workspace" do
    add("Uceda", "oo-THEH-dah")
    [ [ "Uceda", "again" ], [ "", "x" ], [ "...", "x" ], [ "x", " " ], [ "x" * 101, "x" ] ].each do |written, spoken|
      assert_raises(ActiveRecord::RecordInvalid) { add(written, spoken) }
    end
    assert_equal "Uceda", Pronunciations::Apply.call(create_workspace(owner: @user), "Uceda")
  end

  private

  def add(written, spoken) = Pronunciations::Save.call(workspace: @workspace, attributes: { written:, spoken: })
  def apply(text) = Pronunciations::Apply.call(@workspace, text)
end
