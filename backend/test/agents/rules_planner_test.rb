require "test_helper"

class RulesPlannerTest < ActiveSupport::TestCase
  CONTEXT = {
    project: { name: "Spot", revision: 7 },
    tracks: [ { id: "voice", name: "Voice", effects: [], segments: [
      { id: "s1", number: 1, text: "Open on Sunday.", speaker_id: "ana", audio_status: "current", generating: false, effects: [] },
      { id: "s2", number: 2, text: "Bring a coat.", speaker_id: "tom", audio_status: "stale", generating: false,
        effects: [ { "type" => "gain", "params" => { "db" => 19.0 } } ] },
      { id: "s3", number: 3, text: "Free on Sunday.", speaker_id: nil, audio_status: "missing", generating: false, effects: [] },
      { id: "s4", number: 4, text: "Bye.", speaker_id: "tom", audio_status: "stale", generating: true, effects: [] }
    ] }, { id: "music", name: "Music", effects: [ { "type" => "gain", "params" => { "db" => -6.0 } } ], segments: [] } ],
    speakers: [ { id: "ana", name: "Ana", voices: [] }, { id: "tom", name: "Tomás", voices: [] },
                { id: "anam", name: "Ana María", voices: [] } ],
    voices: [ { provider: "mock", id: "mock-bass", name: "Bass" } ],
    effects: AudioProcessing::Effects::ALL.values.map { |effect|
      { type: effect.type, params: effect.parameters.transform_values { { min: _1.range.min, max: _1.range.max } } }
    },
    focus_segment_id: nil
  }.freeze

  {
    'Change segment 2 to "Bring a hat."' => [ [ "update_segment_text", { segment_id: "s2", text: "Bring a hat." } ] ],
    "please make line 2 say “Remove segment 1, then go.”" =>
      [ [ "update_segment_text", { segment_id: "s2", text: "Remove segment 1, then go." } ] ],
    'Replace "Sunday" with "Monday".' =>
      [ [ "update_segment_text", { segment_id: "s1", text: "Open on Monday." } ],
        [ "update_segment_text", { segment_id: "s3", text: "Free on Monday." } ] ],
    'Replace "Sunday" with "Monday" in segment 3, then change "Free" to "Paid"' =>
      [ [ "update_segment_text", { segment_id: "s3", text: "Free on Monday." } ],
        [ "update_segment_text", { segment_id: "s3", text: "Paid on Monday." } ] ],
    "Give segments 1, 2 and 3 to ana maría" =>
      %w[s1 s2 s3].map { [ "change_segment_speaker", { segment_id: _1, speaker_id: "anam" } ] },
    "Use Tomás for segment 1 and regenerate it at speed 1.2" =>
      [ [ "change_segment_speaker", { segment_id: "s1", speaker_id: "tom" } ],
        [ "generate_speech", { segment_id: "s1", speed: 1.2 } ] ],
    "Use the bass voice for Ana" =>
      [ [ "change_speaker_voice", { speaker_id: "ana", provider: "mock", voice_id: "mock-bass" } ] ],
    "Change Ana's voice to mock-bass" =>
      [ [ "change_speaker_voice", { speaker_id: "ana", provider: "mock", voice_id: "mock-bass" } ] ],
    'Add "See you there." as Ana to the track Voice' =>
      [ [ "add_segment", { track_id: "voice", text: "See you there.", speaker_id: "ana" } ] ],
    "Remove segment 4" => [ [ "remove_segment", { segment_id: "s4" } ] ],
    "Regenerate only the segments whose text changed." => [ [ "generate_speech", { segment_id: "s2" } ] ],
    'Change segment 1 to "Closed." and generate the changed segments' =>
      [ [ "update_segment_text", { segment_id: "s1", text: "Closed." } ],
        [ "generate_speech", { segment_id: "s1" } ], [ "generate_speech", { segment_id: "s2" } ] ],
    "Regenerate Ana's lines" => [ [ "generate_speech", { segment_id: "s1" } ] ],
    "Regenerate segment 1 and then remove it" =>
      [ [ "generate_speech", { segment_id: "s1" } ], [ "remove_segment", { segment_id: "s1" } ] ],
    "Compare versions 3 and 5" => [ [ "compare_revisions", { from: 3, to: 5 } ] ],
    "Compare with revision 3" => [ [ "compare_revisions", { from: 3, to: 7 } ] ],
    "Move segment 3 before segment 1" => [ [ "move_segment", { segment_id: "s3", position: 1 } ] ],
    "Move segment 1 after segment 3" => [ [ "move_segment", { segment_id: "s1", position: 3 } ] ],
    "Move segment 1 to the end, then move segment 2 after segment 1" =>
      [ [ "move_segment", { segment_id: "s1", position: 4 } ], [ "move_segment", { segment_id: "s2", position: 4 } ] ],
    "Move segment 2 to the track Music" => [ [ "move_segment", { segment_id: "s2", position: 1, track_id: "music" } ] ],
    'Rename the track Music to "Sound bed"' => [ [ "rename_track", { track_id: "music", name: "Sound bed" } ] ],
    "Delete the track Music" => [ [ "remove_track", { track_id: "music" } ] ],
    "Add a subtle radio effect to the whole Voice track" =>
      [ [ "apply_track_effect", { track_id: "voice", effect: "radio", params: { "amount" => 25 } } ] ],
    "Make the track Music a bit quieter" =>
      [ [ "apply_track_effect", { track_id: "music", effect: "gain", params: { "db" => -9 } } ] ],
    "Remove the gain effect from the track Music" => [ [ "remove_track_effect", { track_id: "music", effect: "gain" } ] ],
    "Add a subtle radio effect to segment 1" =>
      [ [ "apply_effect", { segment_id: "s1", effect: "radio", params: { "amount" => 25 } } ] ],
    "Apply noise reduction to segment 1" =>
      [ [ "apply_effect", { segment_id: "s1", effect: "noise_reduction", params: {} } ] ],
    "Make segments 1 and 2 louder" =>
      [ [ "apply_effect", { segment_id: "s1", effect: "gain", params: { "db" => 3 } } ],
        [ "apply_effect", { segment_id: "s2", effect: "gain", params: { "db" => 20 } } ] ],
    "Make segment 1 a bit slower" =>
      [ [ "apply_effect", { segment_id: "s1", effect: "speed", params: { "factor" => 0.9 } } ] ],
    "Remove all effects from segment 2" => [ [ "remove_effect", { segment_id: "s2", effect: "gain" } ] ],
    "Export the project as MP3" => [ [ "export_project", { format: "mp3" } ] ],
    "Go back to revision 3" => [ [ "restore_revision", { number: 3 } ] ]
  }.each do |instruction, steps|
    test("understands: #{instruction}") { assert_equal steps, plan(instruction).steps.map(&:values) }
  end

  {
    "Remove the echo from segment 2" => "did not understand",
    'Change segment 1 to "Hi" and make it sound happier' => "make it sound happier",
    "Remove everything" => "did not understand",
    "Regenerate segment 9" => "no segment 9",
    "Remove this segment" => "Say which segment",
    'Replace "Tuesday" with "Monday"' => "does not appear",
    "Compare revisions 3 and 50" => "no revision 50",
    'Add "Hi"' => "which track",
    "Remove the radio effect from segment 2" => "no such effect",
    "Remove the radio effect from the track Music" => "no such effect",
    "Make the track Music quieter and remove it" => "Name the track again",
    "Add a strong gain effect to segment 1" => "Only the radio effect",
    "Move segment 1 to position 9" => "has 4 segments",
    'Add "Hi" to the track Voice and generate it' => "Apply the new segment first",
    'Go back to revision 3 and change segment 1 to "Hi"' => "on its own",
    "..." => "For example"
  }.each do |instruction, message|
    test("plans nothing for: #{instruction}") do
      result = plan(instruction)
      assert_empty result.steps
      assert_includes result.reply, message
    end
  end

  test "this and it mean the chosen segment" do
    assert_equal [ { segment_id: "s3" } ], plan("Remove this segment", focus_segment_id: "s3").steps.pluck(:arguments)
    assert_equal [ { segment_id: "s3", text: "Hi" } ],
                 plan('Make it say "Hi"', focus_segment_id: "s3").steps.pluck(:arguments)
  end

  private

  def plan(instruction, **context)
    AgentPlanners::Rules.new.plan(instruction:, context: CONTEXT.merge(context), tools: AgentTools.all)
  end
end
