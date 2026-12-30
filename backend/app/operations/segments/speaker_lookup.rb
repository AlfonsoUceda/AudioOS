module Segments
  # Resolves a speaker within the project's own workspace.
  class SpeakerLookup
    def self.call(project, speaker_id)
      return if speaker_id.nil?

      project.workspace.speakers.find_by(id: speaker_id) ||
        raise(DomainError.new("speaker_not_found", "The speaker does not exist in this workspace."))
    end
  end
end
