require "test_helper"

class AgentsTest < ActiveSupport::TestCase
  setup { build_project(text: "Open on Sunday") }

  test "a plan is previewed without changing the project" do
    head = @project.reload.head_revision_number
    session = nil
    assert_no_difference [ -> { ProjectRevision.count }, -> { Generation.count }, -> { Segment.count } ] do
      session = ask('Replace "Sunday" with "Monday" and generate it')
    end

    assert_equal "awaiting_approval", session.status
    assert_equal [ "Change the text of segment 1", "Generate audio for segment 1" ], session.steps.pluck("summary")
    assert_equal({ "from" => "Open on Sunday", "to" => "Open on Monday" }, text_change(session))
    assert_equal({ "generations" => 1, "characters" => 14, "cost_micros" => 0 }, session.estimate)
    assert_equal "Open on Sunday", @segment.reload.text
    assert_equal head, @project.reload.head_revision_number
    assert_no_enqueued_jobs(only: Generations::ExecuteJob)
  end

  test "approval applies every step as one revision and starts the generations" do
    session = ask('Replace "Sunday" with "Monday", add "Bye" as Narrator, and regenerate segment 1')
    head = @project.reload.head_revision_number
    assert_enqueued_with(job: Generations::ExecuteJob) { approve(session) }

    assert_equal [ "applied", @user, head + 1 ], [ session.status, session.decided_by, session.result_revision_number ]
    revision = @project.revisions.order(:number).last
    assert_equal [ head + 1, "agent.applied", session.id ],
                 [ revision.number, revision.operation, revision.details["agent_session_id"] ]
    assert_equal [ "Open on Monday", "Bye" ], @track.segments.reload.map(&:text)
    assert_equal [ "Open on Monday" ], Generation.find(session.generation_ids).map(&:text)

    perform_enqueued_jobs
    assert_equal "current", @segment.reload.audio_status
  end

  test "when a step fails on approval, nothing is applied and the plan stays open" do
    session = ask('Change segment 1 to "Hi" and regenerate it')
    @speaker.voices.destroy_all

    error = assert_raises(DomainError) { approve(session) }
    assert_equal "voice_mapping_missing", error.code
    assert_equal "Open on Sunday", @segment.reload.text
    assert_equal "awaiting_approval", session.reload.status
    # The failed attempt must not leave the project open for changes without a revision.
    assert_difference(-> { @project.revisions.count }) { edit("Later") }
  end

  test "a plan is refused once the content it was made for has changed" do
    session = ask('Change segment 1 to "Hi"')
    edit("Edited by someone else")

    assert_equal "plan_outdated", assert_raises(DomainError) { approve(session) }.code
    assert_equal "outdated", session.reload.status
    assert_equal "Edited by someone else", @segment.reload.text
  end

  test "audio that finishes in the meantime does not make a plan outdated, and is not paid for twice" do
    session = ask("Generate the changed segments")
    generate

    assert_no_difference(-> { Generation.count }) { approve(session) }
    assert_equal "applied", session.status
    assert_nil session.result_revision_number
  end

  test "a plan is decided once" do
    session = ask('Change segment 1 to "Hi"')
    Agents::Reject.call(session:, reviewer: @user)

    assert_equal "rejected", session.status
    assert_equal "not_awaiting_approval", assert_raises(DomainError) { approve(session) }.code
    assert_equal "Open on Sunday", @segment.reload.text
  end

  test "comparing revisions needs no approval" do
    edit("Open on Monday")
    session = ask("Compare with revision 3")

    assert_equal "answered", session.status
    assert_equal({ "from" => "Open on Sunday", "to" => "Open on Monday" }, text_change(session))
  end

  test "restoring also brings back the project's name" do
    Projects::Update.call(project: @project, author: @user, attributes: { name: "Renamed" })
    session = approve(ask("Go back to revision 3"))

    assert_equal "Radio spot", @project.reload.name
    assert_equal "Radio spot", @project.revisions.find_by!(number: session.result_revision_number).snapshot["project"]["name"]
  end

  test "effects and order change without generating again" do
    generate
    second = Segments::Create.call(track: @track, author: @user, text: "Second", speaker_id: @speaker.id)
    session = ask("Add a subtle radio effect to segment 1, make it louder and move segment 2 before segment 1")

    assert_equal "Set the effect radio on segment 1 to amount 25", session.steps.first["summary"]
    assert_empty @segment.reload.effects
    assert_equal 0, ProcessedTake.count
    assert_no_difference(-> { Generation.count }) { approve(session) }
    assert_equal %w[radio gain], @segment.reload.effects.pluck("type")
    assert_equal [ second, @segment ], @track.segments.reload.to_a
    assert_equal 1, @project.revisions.where(operation: "agent.applied").count
  end

  test "an effect goes on a whole track and comes off again" do
    session = approve(ask("Add a strong radio effect to the track Voice"))
    assert_equal "Set the effect radio on the track Voice to amount 85", session.steps.sole["summary"]
    assert_equal [ [ "radio" ], [] ], [ @track.reload.effects.pluck("type"), @segment.reload.effects ]

    approve(ask("Remove the radio effect from the track Voice"))
    assert_empty @track.reload.effects

    refused = ask("Add the fade effect to the track Voice")
    assert_equal [ "invalid_effects", "Effect 'fade' cannot be used on a track." ], [ refused.error_code, refused.error_message ]
  end

  test "an export is queued only after approval, and never with outdated audio" do
    assert_equal "audio_missing", ask("Export as MP3").error_code

    generate
    session = nil
    assert_no_difference(-> { Render.count }) { session = ask("Export as MP3") }
    assert_equal "awaiting_approval", session.status
    approve(session)
    assert_equal [ "mp3", @project.reload.head_revision_number ],
                 Render.sole.then { [ _1.settings["format"], _1.project_revision.number ] }
  end

  test "changing a voice warns about its reach" do
    session = ask("Use the bass voice for Narrator")

    assert_includes session.steps.first["warning"], "every project"
    assert_equal "mock-alto", @speaker.voice_id_for("mock")
    approve(session)
    assert_equal "mock-bass", @speaker.voice_id_for("mock")
  end

  test "a planner cannot reach outside the project, whatever it proposes" do
    own = @segment
    outsider = @user
    build_project
    foreign_voice = { speaker_id: @speaker.id, provider: "mock", voice_id: "mock-bass" }
    foreign = { segment_id: @segment.id }
    @project = own.project
    @user = outsider

    [ [ "remove_segment", foreign ], [ "change_speaker_voice", foreign_voice ],
      [ "update_segment_text", foreign.merge(text: "x") ], [ "restore_revision", { number: 99 } ],
      [ "add_segment", { track_id: @track.id, text: "x" } ], [ "remove_segment", { segment_id: "nonsense" } ],
      [ "remove_segment", {} ], [ "remove_segment", { segment_id: own.id, force: true } ],
      [ "update_segment_text", { segment_id: own.id, text: 5 } ], [ "update_segment_text", { segment_id: own.id, text: "" } ],
      [ "move_segment", foreign.merge(position: 1) ], [ "apply_effect", foreign.merge(effect: "radio") ],
      [ "apply_track_effect", { track_id: @track.id, effect: "radio" } ],
      [ "remove_track", { track_id: @track.id } ], [ "move_segment", { segment_id: own.id, position: 1, track_id: @track.id } ],
      [ "drop_database", {} ] ].each do |step|
      ScriptedPlanner.install { [ step ] }
      session = ask("Anything")
      assert_equal [ "failed", "invalid_plan" ], [ session.status, session.error_code ], step.inspect
    end
  end

  test "a request the domain refuses fails with the reason" do
    Segments::Update.call(segment: @segment, author: @user, attributes: { speaker_id: nil })
    session = ask("Regenerate segment 1")

    assert_equal [ "failed", "speaker_missing" ], [ session.status, session.error_code ]
  end

  test "a planner failure is recorded" do
    ScriptedPlanner.install { raise AgentPlanners::Error, "The model did not answer." }
    assert_equal [ "failed", "The model did not answer." ], ask("Hi").then { [ _1.status, _1.error_message ] }

    ScriptedPlanner.install { raise "bug" }
    session = request("Hi")
    assert_raises(RuntimeError) { Agents::DraftPlan.call(session.id) }
    assert_equal "internal_error", session.reload.error_code
  end

  test "a plan cannot generate without limit" do
    ScriptedPlanner.install { |context|
      id = context[:tracks][0][:segments][0][:id]
      Array.new(Agents::Run::MAX_GENERATIONS + 1) { [ "generate_speech", { segment_id: id, speed: 1.0 } ] }
    }
    assert_equal "plan_too_large", ask("Hi").error_code
  end

  test "requests whose worker died are failed" do
    session = request("Hi")
    travel(11.minutes) { assert_equal 1, Agents::FailStalled.call }
    assert_equal "stalled", session.reload.error_code
    Agents::DraftPlan.call(session.id)
    assert_equal "failed", session.reload.status
  end

  private

  def request(instruction) = Agents::Request.call(project: @project, requester: @user, instruction:)
  def ask(instruction) = request(instruction).tap { Agents::DraftPlan.call(_1.id) }.reload
  def approve(session) = Agents::Approve.call(session:, approver: @user)
  def edit(text) = Segments::Update.call(segment: @segment, author: @user, attributes: { text: })
  def text_change(session) = session.changes_preview["segments"]["changed"][0]["fields"]["text"]
end
