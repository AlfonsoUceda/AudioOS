require "test_helper"

# Uses the real queue: the guarantee under test is that both rows share one transaction.
class GenerationEnqueueTest < ActiveSupport::TestCase
  setup do
    build_project
    @adapter = Generations::ExecuteJob.queue_adapter
    Generations::ExecuteJob.queue_adapter = :solid_queue
  end
  teardown { Generations::ExecuteJob.queue_adapter = @adapter }

  test "the job is rolled back together with the generation" do
    Generation.transaction(requires_new: true) do
      request_generation
      assert_equal 1, SolidQueue::Job.count
      raise ActiveRecord::Rollback
    end

    assert_equal [ 0, 0 ], [ Generation.count, SolidQueue::Job.count ]
  end
end
