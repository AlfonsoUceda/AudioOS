require "test_helper"

class WorkflowRunsTest < ActiveSupport::TestCase
  GENERATE = { "operation" => "generate_speech" }.freeze

  setup { build_project }

  test "a production runs from text to a finished file" do
    second = add_segment("Second line")
    run = start([ effects_step("gain"), GENERATE, approval_step, export_step(format: "mp3") ])

    assert_equal "awaiting_approval", run.status
    assert_equal %w[succeeded awaiting_approval pending pending], statuses(run)
    assert_equal({ "generations" => 2, "characters" => 32, "cost_micros" => 0 }, approval(run).estimate)
    assert_equal 0, Generation.count
    assert_equal [ %w[gain], %w[gain] ], [ @segment, second ].map { _1.reload.effects.pluck("type") }
    assert_equal 1, @project.revisions.where(operation: "workflow.effects_applied").count

    approve(run)
    assert_equal [ "review", "Listen", @project.reload.head_revision_number ],
                 approval(run).then { [ _1.kind, _1.message, _1.revision_number ] }
    assert_equal 0, Render.count

    approve(run)
    assert_equal "succeeded", run.status
    assert_equal %w[succeeded] * 4, statuses(run)
    render = Render.sole
    assert_equal({ "render_id" => render.id, "revision" => @project.reload.head_revision_number, "asset_id" => render.asset_id },
                 run.steps.last.output)
  end

  test "whoever approves the cost requests the audio" do
    editor = create_user("Eve")
    @workspace.memberships.create!(user: editor, role: "editor")
    approve(start([ GENERATE ]), user: editor)

    assert_equal editor, Generation.sole.requested_by
  end

  test "nothing is paid for when the audio is up to date, or already on its way" do
    generate
    running = add_segment("Second line").then { request_generation(_1) }
    run = start([ GENERATE ], work: false)
    Workflows::Advance.call(run.id) # Before the other job runs.
    work_through

    assert_equal "succeeded", run.reload.status
    assert_equal [ running.id ], run.steps.sole.output["generation_ids"]
    assert_equal 2, Generation.count
    assert_equal 0, Approval.count
  end

  test "an approval of text that changed since is asked for again" do
    run = start([ GENERATE ])
    first = approval(run)
    edit("A much longer text than before")

    assert_equal "approval_outdated", assert_raises(DomainError) { approve(run) }.code
    assert_equal 0, Generation.count
    assert_equal "outdated", first.reload.status
    assert_equal 30, approval(run).estimate["characters"]
    approve(run)
    assert_equal "succeeded", run.status
  end

  test "a cost approval is outdated by a changed voice, but not by having less to generate" do
    second = add_segment("Second line")
    run = start([ GENERATE ])
    generate(second)
    assert_difference(-> { Generation.count }, 1) { approve(run) }

    [ @segment, second ].each { edit("New", _1) }
    run = start([ GENERATE ])
    Speakers::MapVoice.call(speaker: @speaker, provider: "mock", voice_id: "mock-bass")
    assert_equal "approval_outdated", assert_raises(DomainError) { approve(run) }.code
  end

  test "a review is outdated by any change to the project" do
    run = start([ approval_step ])
    generate

    assert_equal "approval_outdated", assert_raises(DomainError) { approve(run) }.code
    approve(run)
    assert_equal "succeeded", run.status
  end

  test "rejecting ends the run, even if the step may fail" do
    run = start([ approval_step.merge("on_failure" => "continue"), export_step ])
    Workflows::Decide.reject(approval: approval(run), user: @user, note: "Too slow")

    assert_equal "rejected", run.reload.status
    assert_equal %w[rejected cancelled], statuses(run)
    assert_equal [ "Too slow", @user ], Approval.sole.then { [ _1.note, _1.decided_by ] }
  end

  test "conditions decide whether a step runs" do
    generate
    run = start([ approval_step.merge("condition" => condition("segments_to_generate", "more_than", 0)),
                  effects_step("gain").merge("condition" => condition("segments", "at_most", 1)) ])

    assert_equal %w[skipped succeeded], statuses(run)
    assert_equal "succeeded", run.status
  end

  test "facts count the segments that need audio" do
    generate
    add_segment("Second line")
    assert_equal({ "segments" => 2, "segments_to_generate" => 1, "characters_to_generate" => 11 }, WorkflowFacts.of(@project))
  end

  test "a failed step stops the run, which continues from there after a retry" do
    run = start([ effects_step("gain"), export_step, effects_step("radio") ])
    assert_equal [ "failed", %w[succeeded failed pending] ], [ run.status, statuses(run) ]
    assert_equal "audio_missing", run.steps.second.error_code

    generate
    Workflows::Retry.call(run:)
    work_through
    assert_equal "succeeded", run.reload.status
    assert_equal [ 1, 1, 1 ], run.steps.map(&:attempts)
    assert_equal %w[gain radio], @segment.reload.effects.pluck("type")
  end

  test "a step can fail without stopping the run" do
    run = start([ export_step.merge("on_failure" => "continue"), effects_step("gain") ])
    assert_equal [ "succeeded", %w[failed succeeded] ], [ run.status, statuses(run) ]
  end

  test "failed speech is reported, and generated again only after another approval" do
    add_segment("Second line")
    ScriptedProvider.install { |call| raise AudioProviders::Error.new("Blocked", code: "content_rejected") if call == 1 }
    run = approve(start([ GENERATE ]))
    assert_equal [ "generation_failed", "1 of 2 segments failed: Blocked" ],
                 run.steps.sole.then { [ _1.error_code, _1.error_message ] }

    Workflows::Retry.call(run:)
    work_through
    assert_equal [ "awaiting_approval", 1 ], [ run.reload.status, approval(run).estimate["generations"] ]
    assert_equal 2, Generation.count
    assert_equal "succeeded", approve(run).status
  end

  test "a failed export is repeated as often as the step allows" do
    generate
    break_audio
    run = start([ export_step.merge("retries" => 2) ])
    assert_equal [ "failed", 3, "processing_failed" ], run.steps.sole.then { [ run.status, _1.attempts, _1.error_code ] }
  end

  test "a retry can succeed" do
    generate
    repair = break_audio
    run = start([ export_step.merge("retries" => 1) ], work: false)
    perform_enqueued_jobs(at: Time.current)
    travel 3.seconds
    perform_enqueued_jobs(at: Time.current)
    assert_equal [ "running", "pending" ], [ run.reload.status, run.steps.sole.status ]

    repair.call
    work_through
    assert_equal [ "succeeded", 2 ], [ run.reload.status, run.steps.sole.attempts ]
  end

  test "an unexpected error leaves nothing half done" do
    add_segment("Second line")
    calls = 0
    original = Segments::SetEffects.method(:call)
    Segments::SetEffects.define_singleton_method(:call) { |**args| (calls += 1) == 2 ? raise("bug") : original.call(**args) }
    run = start([ effects_step("gain") ])

    assert_equal [ "failed", "internal_error" ], [ run.status, run.steps.sole.error_code ]
    assert_empty @segment.reload.effects
  ensure
    Segments::SetEffects.define_singleton_method(:call, original)
  end

  test "steps work only on the segments they name" do
    other = Speakers::Create.call(workspace: @workspace, name: "Guest", voices: [])
    music = Tracks::Create.call(project: @project, author: @user, name: "Music")
    elsewhere = Segments::Create.call(track: music, author: @user, text: "La", speaker_id: other.id)
    start([ effects_step("gain", "track" => "voice"), effects_step("radio", "speaker_id" => other.id) ])
    assert_equal [ %w[gain], %w[radio] ], [ @segment, elsewhere ].map { _1.reload.effects.pluck("type") }

    run = start([ effects_step("gain", "track" => "Voices") ])
    assert_equal "no_matching_segments", run.steps.sole.error_code
  end

  test "an effect the segment already has gets the new settings and keeps its place" do
    Segments::SetEffects.call(segment: @segment, author: @user, effects: [ { "type" => "gain" }, { "type" => "radio" } ])
    start([ { "operation" => "apply_effects",
              "params" => { "effects" => [ { "type" => "gain", "params" => { "db" => -2 } } ] } } ])

    assert_equal [ [ "gain", { "db" => -2.0 } ], [ "radio", @segment.reload.effects[1]["params"] ] ],
                 @segment.effects.map(&:values)
  end

  test "changing a workflow does not affect a run in progress" do
    run = start([ approval_step, effects_step("gain") ])
    Workflows::Update.call(workflow: run.workflow, attributes: { steps: [ export_step ] })
    approve(run)

    assert_equal [ 1, 2 ], [ run.workflow_version, run.workflow.reload.version ]
    assert_equal %w[gain], @segment.reload.effects.pluck("type")
  end

  test "a project has one active run, until it is cancelled" do
    run = start([ approval_step, export_step ])
    assert_equal "workflow_active", assert_raises(DomainError) { start([ export_step ]) }.code

    Workflows::Cancel.call(run:, user: @user)
    assert_equal [ "cancelled", @user, %w[cancelled cancelled] ], [ run.status, run.cancelled_by, statuses(run) ]
    assert_equal "not_awaiting_approval",
                 assert_raises(DomainError) { Workflows::Decide.approve(approval: Approval.sole, user: @user) }.code
    start([ export_step ])
    assert_equal "workflow_finished", assert_raises(DomainError) { Workflows::Cancel.call(run:, user: @user) }.code
  end

  test "an old failed run cannot continue while another is active" do
    failed = start([ export_step ])
    start([ approval_step ])
    assert_equal "workflow_active", assert_raises(DomainError) { Workflows::Retry.call(run: failed) }.code
    assert_equal "failed", failed.reload.status
  end

  test "duplicate jobs do not advance a waiting run or multiply its checks" do
    request_generation
    run = start([ GENERATE ], work: false)
    Workflows::Advance.call(run.id)
    clear_enqueued_jobs
    3.times { Workflows::Advance.call(run.id) }
    assert_no_enqueued_jobs
  end

  test "a run whose job was lost is woken" do
    run = start([ effects_step("gain") ], work: false)
    clear_enqueued_jobs
    Workflows::WakeOverdueJob.perform_now
    assert_no_enqueued_jobs

    travel 2.minutes
    Workflows::WakeOverdueJob.perform_now
    work_through
    assert_equal "succeeded", run.reload.status
  end

  private

  def start(steps, work: true)
    start_workflow(steps).tap { work_through if work }.reload
  end

  def approve(run, user: @user)
    Workflows::Decide.approve(approval: approval(run), user:)
    work_through
    run.reload
  end

  def approval(run) = run.approvals.where(status: "pending").sole
  def statuses(run) = run.steps.reload.map(&:status)
  def add_segment(text) = Segments::Create.call(track: @track, author: @user, text:, speaker_id: @speaker.id)
  def edit(text, segment = @segment) = Segments::Update.call(segment: segment.reload, author: @user, attributes: { text: })
  def condition(fact, is, value) = { "fact" => fact, "is" => is, "value" => value }

  def effects_step(type, only = nil)
    { "operation" => "apply_effects", "params" => { "effects" => [ { "type" => type } ], "only" => only } }
  end

  # Returns a way to repair it.
  def break_audio
    blob = @segment.reload.current_generation.asset.blob
    path = blob.service.path_for(blob.key)
    good = File.binread(path)
    bad = "not audio"
    File.binwrite(path, bad)
    -> { File.binwrite(path, good) }
  end
end
