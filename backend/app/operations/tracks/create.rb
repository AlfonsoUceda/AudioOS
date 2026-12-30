module Tracks
  class Create
    def self.call(project:, author:, name:)
      Revisions::Commit.call(project:, author:, operation: "track.created") do
        project.all_tracks.create!(name:, position: project.all_tracks.kept.maximum(:position).to_i + 1)
      end
    end
  end
end
