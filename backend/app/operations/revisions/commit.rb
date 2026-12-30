module Revisions
  # The only way to change a project. Runs the block while holding the project's row lock, then
  # records the resulting state as a new revision in the same transaction. A block that changes
  # nothing records nothing.
  #
  # A commit inside another commit of the same project joins it, so an operation made of other
  # operations records one revision.
  class Commit
    def self.call(project:, author:, operation:, details: {}, &change)
      return yield if open_projects.include?(project.id)

      Project.transaction do
        project.lock!
        result = while_open(project, &change)
        snapshot = Snapshot.of(project.reload) # Nested operations may have used another instance.
        head = project.revisions.find_by(number: project.head_revision_number)

        if head.nil? || Snapshot.read(head) != snapshot
          number = project.head_revision_number + 1
          project.revisions.create!(author:, operation:, details:, number:, snapshot:)
          project.update!(head_revision_number: number)
        end
        result
      end
    end

    def self.while_open(project)
      open_projects << project.id
      yield
    ensure
      open_projects.delete(project.id)
    end

    def self.open_projects = ActiveSupport::IsolatedExecutionState[:audioos_open_commits] ||= Set.new
    private_class_method :while_open, :open_projects
  end
end
