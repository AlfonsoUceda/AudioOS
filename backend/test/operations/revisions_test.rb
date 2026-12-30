require "test_helper"

class RevisionsTest < ActiveSupport::TestCase
  setup { build_project(text: "First text") }

  test "every change records a numbered revision with its author" do
    revisions = @project.revisions.order(:number)

    assert_equal %w[project.created track.created segment.created], revisions.map(&:operation)
    assert_equal [ 1, 2, 3 ], revisions.map(&:number)
    assert_equal [ @user.id ], revisions.map(&:author_id).uniq
  end

  test "an edit that changes nothing records nothing" do
    assert_no_difference -> { @project.revisions.count } do
      Segments::Update.call(segment: @segment, author: @user, attributes: { text: "First text" })
    end
  end

  test "a failed edit leaves neither a change nor a revision" do
    assert_no_difference -> { @project.revisions.count } do
      assert_raises(ActiveRecord::RecordInvalid) do
        Segments::Update.call(segment: @segment, author: @user, attributes: { text: "" })
      end
    end
    assert_equal "First text", @segment.reload.text
  end

  test "revisions cannot be changed or destroyed" do
    revision = @project.revisions.first

    assert_raises(ActiveRecord::ReadOnlyRecord) { revision.update!(operation: "tampered") }
    assert_raises(ActiveRecord::ReadOnlyRecord) { revision.destroy! }
  end

  test "compare reports added, removed and changed segments" do
    before = @project.reload.head_revision_number
    second = Segments::Create.call(track: @track, author: @user, text: "Second")
    Segments::Update.call(segment: @segment, author: @user, attributes: { text: "New text" })
    middle = @project.reload.head_revision_number
    Segments::Discard.call(segment: second, author: @user)

    first_diff = compare(before, middle)
    assert_equal [ second.id ], first_diff[:segments][:added].pluck(:id)
    assert_equal [ { id: @segment.id, fields: { "text" => { from: "First text", to: "New text" } } } ],
                 first_diff[:segments][:changed]
    assert_equal [ second.id ], compare(middle, @project.reload.head_revision_number)[:segments][:removed].pluck(:id)
  end

  test "restore brings back text, discarded segments and the original audio without regenerating" do
    original = generate
    good = @project.reload.head_revision_number
    Segments::Update.call(segment: @segment, author: @user, attributes: { text: "Changed" })
    generate
    Segments::Discard.call(segment: @segment, author: @user)
    late = Tracks::Create.call(project: @project, author: @user, name: "Added later")

    assert_no_difference -> { Generation.count } do
      Revisions::Restore.call(revision: @project.revisions.find_by!(number: good), author: @user)
    end

    @segment.reload
    assert_equal "First text", @segment.text
    assert_not @segment.discarded?
    assert_equal original.asset_id, @segment.current_generation.asset_id
    assert_equal "current", @segment.audio_status
    assert late.reload.discarded?

    head = @project.reload.revisions.order(:number).last
    assert_equal "project.restored", head.operation
    assert_equal @project.revisions.find_by!(number: good).snapshot, head.snapshot
  end

  private

  def compare(from, to)
    Revisions::Compare.call(from: @project.revisions.find_by!(number: from), to: @project.revisions.find_by!(number: to))
  end
end
