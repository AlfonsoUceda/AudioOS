module Projects
  class Create
    def self.call(workspace:, author:, name:, description: nil)
      Project.transaction do
        project = workspace.projects.create!(name:, description:)
        Revisions::Commit.call(project:, author:, operation: "project.created") { project }
      end
    end
  end
end
