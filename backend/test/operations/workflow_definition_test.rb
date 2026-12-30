require "test_helper"

class WorkflowDefinitionTest < ActiveSupport::TestCase
  setup { build_project }

  test "steps are completed with their defaults" do
    steps = define(
      { "operation" => "apply_effects", "params" => { "effects" => [ { "type" => "gain" } ], "only" => { "track" => " Voice " } } },
      { "operation" => "generate_speech", "condition" => { "fact" => "segments", "is" => "more_than", "value" => 0 } },
      { "operation" => "request_approval", "params" => { "message" => "Listen" }, "on_failure" => "continue" },
      { "operation" => "export", "retries" => 2 }
    )

    assert_equal [ { "type" => "gain", "params" => { "db" => 3.0 } } ], steps[0]["params"]["effects"]
    assert_equal({ "track" => "Voice" }, steps[0]["params"]["only"])
    assert_equal({ "provider" => nil, "model" => nil, "options" => {}, "only" => {} }, steps[1]["params"])
    assert_equal [ "stop", "stop", "continue", "stop" ], steps.pluck("on_failure")
    assert_equal steps, define(*steps)
  end

  test "anything a step does not know is refused, naming the step" do
    foreign = create_speaker(create_workspace(owner: @user), name: "Elsewhere")
    condition = { "fact" => "segments", "is" => "more_than", "value" => 0 }
    [ "text", {}, { "operation" => "drop" }, export_step.merge("if" => "x"), export_step(format: "exe"), export_step(gap: 1),
      { "operation" => "export", "params" => [] }, export_step.merge("retries" => 4), export_step.merge("on_failure" => "ignore"),
      export_step.merge("condition" => condition.merge("fact" => "weather")),
      export_step.merge("condition" => condition.merge("value" => "0")), export_step.merge("condition" => condition.except("is")),
      { "operation" => "request_approval" }, { "operation" => "request_approval", "params" => { "message" => " " } },
      { "operation" => "apply_effects", "params" => { "effects" => [] } },
      { "operation" => "apply_effects", "params" => { "effects" => [ { "type" => "echo" } ] } },
      generate("only" => { "speaker_id" => foreign.id }), generate("only" => { "speaker_id" => "nonsense" }),
      generate("only" => { "track" => 1 }), generate("only" => { "track" => "" }), generate("provider" => "nobody"),
      generate("model" => "nothing"), generate("options" => { "speed" => "fast" }) ].each do |step|
      error = assert_raises(DomainError, step.inspect) { define(export_step, step) }
      assert_equal "invalid_workflow", error.code
      assert_match(/\AStep 2: /, error.message)
    end
  end

  test "speech is never retried automatically, because each attempt can cost money" do
    assert_raises(DomainError) { define({ "operation" => "generate_speech", "retries" => 1 }) }
  end

  test "the number of steps is limited" do
    [ nil, {}, [], Array.new(31) { export_step } ].each do |steps|
      assert_raises(DomainError) { Workflows::Definition.call(steps, workspace: @workspace) }
    end
  end

  private

  def define(*steps) = Workflows::Definition.call(steps, workspace: @workspace)
  def generate(params) = { "operation" => "generate_speech", "params" => params }
end
