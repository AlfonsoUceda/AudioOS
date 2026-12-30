require "test_helper"

class SpendingLimitTest < ActiveSupport::TestCase
  COST = 630 # The segment's 21 characters with the other provider.

  setup do
    build_project
    OtherProvider.install
    Speakers::MapVoice.call(speaker: @speaker, provider: "other", voice_id: "other-1")
  end

  test "speech is accepted up to the limit, counting what is spent and what is waiting" do
    limit(COST * 3)
    generate(provider: "other")
    request_generation(provider: "other")
    assert_equal({ limit_micros: COST * 3, spent_micros: COST, reserved_micros: COST }, month)

    last = request_generation(provider: "other", idempotency_key: "last")
    error = assert_refused { request_generation(provider: "other") }
    assert_equal "This can cost up to $0.00063, which would pass the workspace's monthly spending limit of $0.00189. " \
                 "$0.00189 is already spent or set aside for work in progress.", error.message
    assert_equal 3, Generation.count
    assert_equal last, request_generation(provider: "other", idempotency_key: "last")
    assert generate(provider: "mock").succeeded?, "Free speech is always allowed"

    travel_to(1.month.from_now) { assert_equal 0, Usage::Limit.new(@workspace.id).to_h[:spent_micros] }
    limit(nil)
    assert request_generation(provider: "other").queued?
  end

  test "a failed generation gives its share back" do
    limit(COST)
    OtherProvider.install
    failing = OtherProvider.new
    def failing.generate_speech(**) = raise(AudioProviders::Error, "Broken")
    AudioProviders.registry = AudioProviders::Registry.new("other" => failing)

    assert generate(provider: "other").failed?
    assert_equal 0, month[:reserved_micros]
    assert request_generation(provider: "other").queued?
  end

  test "a limit lowered below what waits stops it before it is paid for" do
    waiting = Array.new(3) { request_generation(provider: "other") }
    limit(COST)
    waiting.each { Generations::Execute.call(_1.id) }

    assert_equal [ [ "succeeded", nil ], [ "failed", "spending_limit_reached" ], [ "failed", "spending_limit_reached" ] ],
                 waiting.map { _1.reload.values_at(:status, :error_code) }
    assert_equal COST, month[:spent_micros]
  end

  test "speech whose cost is unknown is refused only while there is a limit" do
    unpriced = OtherProvider.new
    def unpriced.max_cost_micros(**) = nil
    AudioProviders.registry = AudioProviders::Registry.new("other" => unpriced)
    assert request_generation(provider: "other").queued?
    limit(1_000_000)
    assert_refused("cost_unknown") { request_generation(provider: "other") }
  end

  test "a workflow is checked as a whole, before it asks for approval" do
    Segments::Create.call(track: @track, author: @user, text: @segment.text, speaker_id: @speaker.id)
    limit(COST * 2 - 1)
    step = { "operation" => "generate_speech", "params" => { "provider" => "other" } }
    run = start_workflow([ step ])
    work_through

    assert_equal [ "failed", "spending_limit_reached" ], [ run.reload.status, run.steps.first.error_code ]
    assert_equal [ 0, 0 ], [ Approval.count, Generation.count ]
  end

  test "an assistant's plan is checked as a whole" do
    only_other_provider
    second = Segments::Create.call(track: @track, author: @user, text: @segment.text, speaker_id: @speaker.id)
    limit(COST * 2 - 1)
    steps = [ @segment, second ].map { [ "generate_speech", { segment_id: _1.id } ] }
    ScriptedPlanner.install { steps }
    assert_equal "spending_limit_reached", ask.error_code

    limit(COST * 2)
    session = ask
    assert_equal "awaiting_approval", session.status, session.error_message
    limit(COST)
    assert_refused { Agents::Approve.call(session:, approver: @user) }
    assert_equal 0, Generation.count
  end

  test "the assistant's own cost is limited and recorded, also when its answer is useless" do
    planner = paid_planner(most: 500, cost: 200) { raise AgentPlanners::Error, "Declined" }
    limit(700)
    2.times { assert_equal "Declined", ask.error_message }
    assert_equal [ [ @project.id, "paid_planner", "test", 200, "USD" ] ] * 2,
                 UsageRecord.pluck(:project_id, :provider, :model, :cost_micros, :cost_currency)
    assert_equal({ limit_micros: 700, spent_micros: 400, reserved_micros: 0 }, month)

    assert_equal "spending_limit_reached", ask.error_code
    assert_equal 2, planner.calls
    row = Usage::Report.call(workspace: @workspace, from: Time.now.utc.to_date, to: Time.now.utc.to_date).sole
    assert_equal [ 2, nil, 400 ], [ row.calls, row.characters, row.cost_micros ]
  end

  test "while the assistant works, the most it can cost is set aside" do
    during = nil
    paid_planner(most: 500, cost: 200) { during = month; AgentPlanners::Plan.new(reply: "Which one?") }
    seen_before_charge = nil
    AgentPlanners.current.before_charge = -> { seen_before_charge = month }
    ask

    assert_equal [ 0, 500 ], seen_before_charge.values_at(:spent_micros, :reserved_micros)
    assert_equal [ 200, 0 ], during.values_at(:spent_micros, :reserved_micros)
  end

  test "a plan shows its price, and is not applied at a higher one" do
    only_other_provider
    ScriptedPlanner.install { [ [ "generate_speech", { segment_id: @segment.id } ] ] }
    session = ask
    assert_equal COST, session.estimate["cost_micros"]

    raise_price
    assert_refused("price_increased") { Agents::Approve.call(session:, approver: @user) }
    assert_equal [ "awaiting_approval", 0 ], [ session.reload.status, Generation.count ]

    only_other_provider
    Agents::Approve.call(session:, approver: @user)
    assert_equal COST, session.reload.estimate["cost_micros"]
  end

  test "a workflow shows its price, and asks again when it rises" do
    only_other_provider
    run = start_workflow([ { "operation" => "generate_speech" } ])
    work_through
    first = run.approvals.sole
    assert_equal COST, first.estimate["cost_micros"]

    raise_price
    Workflows::Decide.approve(approval: first, user: @user)
    second = run.approvals.where(status: "pending").sole
    assert_equal [ "awaiting_approval", COST * 2, 0 ], [ run.reload.status, second.estimate["cost_micros"], Generation.count ]

    Workflows::Decide.approve(approval: second, user: @user)
    work_through
    assert_equal "succeeded", run.reload.status
  end

  test "a plan with an unknown price says so" do
    unpriced = OtherProvider.new
    def unpriced.max_cost_micros(**) = nil
    AudioProviders.registry = AudioProviders::Registry.new("other" => unpriced)
    ScriptedPlanner.install { [ [ "generate_speech", { segment_id: @segment.id } ] ] }
    assert_equal({ "generations" => 1, "characters" => 21, "cost_micros" => nil }, ask.estimate)
  end

  private

  def raise_price
    dearer = OtherProvider.new
    def dearer.max_cost_micros(text:, **) = text.length * 60
    AudioProviders.registry = AudioProviders::Registry.new("other" => dearer)
  end

  class PaidPlanner < AgentPlanners::Base
    attr_reader :calls
    attr_writer :before_charge

    def initialize(most, cost, script)
      @most, @cost, @script, @calls = most, cost, script, 0
    end

    def version = "test"
    def max_cost_micros(**) = @most

    def plan(**)
      @calls += 1
      @before_charge&.call
      yield @cost
      @script.call
    end
  end

  def paid_planner(most:, cost:, &script) = AgentPlanners.current = PaidPlanner.new(most, cost, script)
  def only_other_provider = AudioProviders.registry = AudioProviders::Registry.new("other" => OtherProvider.new)
  def limit(micros) = Workspaces::SetSpendingLimit.call(workspace: @workspace, micros:)
  def month = Usage::Limit.new(@workspace.id).to_h

  def ask
    session = Agents::Request.call(project: @project, requester: @user, instruction: "Do it")
    Agents::DraftPlan.call(session.id)
    session.reload
  end

  def assert_refused(code = "spending_limit_reached", &)
    assert_raises(DomainError, &).tap { assert_equal code, _1.code }
  end
end
