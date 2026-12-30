require "test_helper"

class ClaudePlannerTest < ActiveSupport::TestCase
  CONTEXT = { project: { name: "Radio" }, tracks: [ { segments: [ { id: "s1", number: 1, text: "Hi" } ] } ] }.freeze

  test "tool calls become steps, in order" do
    content = [ { type: "text", text: "Here is the plan." }, call("remove_segment", segment_id: "s1"),
                call("rename_track", track_id: "t1", name: "Intro") ]
    FakeClaudeApi.open(content:, stop_reason: "tool_use") do |api|
      plan = plan_with(api)

      assert_equal [ { tool: "remove_segment", arguments: { segment_id: "s1" } },
                     { tool: "rename_track", arguments: { track_id: "t1", name: "Intro" } } ], plan.steps
      assert_nil plan.reply
    end
  end

  test "sends the project, the request and every tool" do
    FakeClaudeApi.open(content: [ { type: "text", text: "Which one?" } ]) do |api|
      assert_equal "Which one?", plan_with(api).reply

      request = api.requests.sole
      assert_equal "Bearer test-key", request[:headers]["authorization"]
      assert_equal AgentPlanners::Claude::DEFAULT_MODEL, request[:body]["model"]
      assert_equal "default", request[:body]["fallbacks"]
      assert_equal AgentTools.all.map(&:name), request[:body]["tools"].map { _1["name"] }
      project, instruction = request[:body]["messages"].sole["content"].map { _1["text"] }
      assert_includes project, CONTEXT.to_json
      assert_equal "Request:\nRemove segment 1", instruction
    end
  end

  test "an unfinished or declined answer is never used as a plan" do
    %w[max_tokens refusal pause_turn].each do |stop_reason|
      FakeClaudeApi.open(content: [ call("remove_segment", segment_id: "s1") ], stop_reason:) do |api|
        assert_raises(AgentPlanners::Error, stop_reason) { plan_with(api) }
      end
    end
  end

  test "API failures and a missing key are planner errors" do
    FakeClaudeApi.open(status: 401) do |api|
      assert_raises(AgentPlanners::Error) { plan_with(api) }
      assert_equal 1, api.requests.size
    end
    assert_raises(AgentPlanners::Error) { AgentPlanners::Claude.new(api_key: nil).plan(instruction: "x", context: {}, tools: []) }
  end

  test "the price of every attempt is reported, also when the answer cannot be used" do
    usage = { input_tokens: 1_000, cache_creation_input_tokens: 400, cache_read_input_tokens: 2_000, output_tokens: 100 }
    FakeClaudeApi.open(model: "claude-opus-5-6", usage:, stop_reason: "max_tokens") do |api|
      costs = []
      assert_raises(AgentPlanners::Error) { plan_with(api) { costs << _1 } }
      assert_equal [ 4_000 + 2_000 + 400 + 2_000 ], costs
    end

    declined = { type: "message", model: "claude-opus-5-6", input_tokens: 1_000, output_tokens: 10, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 }
    answered = declined.merge(type: "fallback_message", model: "claude-opus-4-8", output_tokens: 100)
    { answered => 4_200 + 7_500, answered.merge(model: "claude-next") => nil }.each do |fallback, cost|
      FakeClaudeApi.open(model: fallback[:model], usage: usage.merge(iterations: [ declined, fallback ])) do |api|
        costs = []
        plan_with(api) { costs << _1 }
        assert_equal [ cost ], costs
      end
    end
  end

  test "the most a request can cost is known in advance, unless the model has no known price" do
    request = { instruction: "Remove segment 1", context: CONTEXT, tools: AgentTools.all }
    most = AgentPlanners::Claude.new(api_key: "test-key", model: "claude-opus-5-6").max_cost_micros(**request)

    assert_operator most, :>, 16_000 * 20
    assert_operator most, :<, 1_000_000
    assert_nil AgentPlanners::Claude.new(api_key: "test-key", model: "claude-next").max_cost_micros(**request)
  end

  test "a long prompt makes the whole request to Haiku more expensive" do
    { 90_000 => 9_000 + 100 + 50, 90_001 => 45_000.5 + 500 + 250 }.each do |input_tokens, cost|
      usage = { input_tokens:, cache_creation_input_tokens: 0, cache_read_input_tokens: 10_000, output_tokens: 100 }
      FakeClaudeApi.open(model: "claude-haiku-5-5", usage:) do |api|
        costs = []
        plan_with(api) { costs << _1 }
        assert_equal [ cost.ceil ], costs
      end
    end
  end

  test "each request can use another model, and the configured one stays the default" do
    build_project
    FakeClaudeApi.open(content: [ { type: "text", text: "Which one?" } ]) do |api|
      AgentPlanners.current = planner(api)
      models = [ "claude-haiku-5-5", nil ].map do |model|
        session = Agents::Request.call(project: @project, requester: @user, instruction: "Hi", model:)
        Agents::DraftPlan.call(session.id)
        assert_equal "answered", session.reload.status, session.error_message
        session.planner_version
      end

      assert_equal %w[claude-haiku-5-5 claude-opus-5-6], models
      assert_equal models, api.requests.map { _1[:body]["model"] }
      assert_equal models, UsageRecord.order(:created_at).pluck(:model)
      error = assert_raises(DomainError) { Agents::Request.call(project: @project, requester: @user, instruction: "Hi", model: "other") }
      assert_equal "unknown_model", error.code
    end
    assert_equal %w[custom claude-opus-5-6 claude-sonnet-5-6 claude-haiku-5-5],
                 AgentPlanners::Claude.new(api_key: "test-key", model: "custom").models.map(&:id)
  end

  test "a plan from the model waits for approval" do
    build_project
    FakeClaudeApi.open(content: [ call("remove_segment", segment_id: @segment.id) ], stop_reason: "tool_use") do |api|
      AgentPlanners.current = planner(api)
      session = Agents::Request.call(project: @project, requester: @user, instruction: "Remove segment 1")
      Agents::DraftPlan.call(session.id)

      assert_equal "awaiting_approval", session.reload.status, session.error_message
      assert_equal [ "claude", AgentPlanners::Claude::DEFAULT_MODEL ], [ session.planner, session.planner_version ]
      assert_nil @segment.reload.discarded_at
      assert_equal [ @workspace.id, @project.id, session.id, "claude", AgentPlanners::Claude::DEFAULT_MODEL, nil, nil ],
                   UsageRecord.sole.values_at(:workspace_id, :project_id, :agent_session_id, :provider, :model, :characters, :cost_micros)
    end
  end

  private

  def call(name, **input) = { type: "tool_use", id: "toolu_#{name}", name:, input: }
  def planner(api) = AgentPlanners::Claude.new(api_key: "test-key", model: AgentPlanners::Claude::DEFAULT_MODEL, base_url: api.url)
  def plan_with(api, &) = planner(api).plan(instruction: "Remove segment 1", context: CONTEXT, tools: AgentTools.all, &)
end
