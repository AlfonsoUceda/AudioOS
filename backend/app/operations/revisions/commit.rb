module Revisions
  # The only way to change a project. Runs the block while holding the project's row lock, then
  # records the resulting state as a new revision in the same transaction. A block that changes
  # nothing records nothing.
  class Commit
    def self.call(project:, author:, operation:, details: {})
      Project.transaction do
        project.lock!
        result = yield
        snapshot = Snapshot.of(project)
        head = project.revisions.find_by(number: project.head_revision_number)

        if head.nil? || Snapshot.read(head) != snapshot
          number = project.head_revision_number + 1
          project.revisions.create!(author:, operation:, details:, number:, snapshot:)
          project.update!(head_revision_number: number)
        end
        result
      end
    end
  end
end
