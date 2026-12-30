require "test_helper"

class ArrangementTest < ActiveSupport::TestCase
  setup do
    build_project(text: "A")
    @b, @c = %w[B C].map { |text| Segments::Create.call(track: @track, author: @user, text:) }
  end

  test "moving renumbers without gaps and clamps past the end" do
    Segments::Move.call(segment: @segment, author: @user, position: 99)
    assert_equal [ [ "B", 1 ], [ "C", 2 ], [ "A", 3 ] ], @track.segments.reload.pluck(:text, :position)
  end

  test "moving to where it already is records no revision" do
    assert_no_difference -> { @project.revisions.count } do
      Segments::Move.call(segment: @b, author: @user, position: 2)
    end
  end

  test "a segment cannot move to another project" do
    other = Projects::Create.call(workspace: @workspace, author: @user, name: "Other")
    track = Tracks::Create.call(project: other, author: @user, name: "Voice")

    error = assert_raises(DomainError) { Segments::Move.call(segment: @b, author: @user, position: 1, track_id: track.id) }
    assert_equal "track_not_found", error.code
  end

  test "restoring brings back the order and a discarded track with its segments" do
    number = @project.reload.head_revision_number
    Segments::Move.call(segment: @c, author: @user, position: 1)
    Tracks::Discard.call(track: @track, author: @user)
    assert_empty @project.tracks.reload

    Revisions::Restore.call(revision: @project.revisions.find_by!(number:), author: @user)
    assert_equal %w[A B C], @project.tracks.reload.first.segments.pluck(:text)
  end

  test "a script is one revision, and restoring removes all of it" do
    number = @project.reload.head_revision_number
    lines = %w[X Y].map { |text| { text:, speaker_id: @speaker.id } }
    assert_difference(-> { @project.revisions.count }, 1) do
      Segments::AddScript.call(track: @track, author: @user, lines:, position: 2)
    end
    assert_equal [ [ "A", 1 ], [ "X", 2 ], [ "Y", 3 ], [ "B", 4 ], [ "C", 5 ] ], @track.segments.reload.pluck(:text, :position)

    Revisions::Restore.call(revision: @project.revisions.find_by!(number:), author: @user)
    assert_equal %w[A B C], @track.segments.reload.pluck(:text)
  end

  test "choosing a take made from other text shows it as stale" do
    take = generate
    Segments::Update.call(segment: @segment, author: @user, attributes: { text: "New" })
    generate
    Generations::Select.call(generation: take, author: @user)

    assert_equal [ take, "stale" ], [ @segment.reload.current_generation, @segment.audio_status ]
  end
end
