module Projects
  class Update
    def self.call(project:, author:, attributes:)
      Revisions::Commit.call(project:, author:, operation: "project.updated") do
        project.update!(attributes.slice(:name, :description))
        project
      end
    end
  end
end
