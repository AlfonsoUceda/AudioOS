# The only things an agent can do. Each tool calls one domain operation.
module AgentTools
  def self.all
    @all ||= [ UpdateSegmentText, ChangeSegmentSpeaker, AddSegment, RemoveSegment, MoveSegment, SetPause, RenameTrack,
               RemoveTrack, ApplyEffect, RemoveEffect,
               ApplyTrackEffect, RemoveTrackEffect, SetTrackDucking, ChangeSpeakerVoice, GenerateSpeech, RestoreRevision, CompareRevisions, ExportProject ].map(&:new)
  end

  def self.fetch(name)
    all.find { _1.name == name } || raise(DomainError.new("invalid_plan", "The plan uses an unknown tool."))
  end
end
