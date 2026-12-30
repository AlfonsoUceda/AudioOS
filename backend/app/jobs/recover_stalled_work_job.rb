class RecoverStalledWorkJob < ApplicationJob
  def perform = [ ProcessedTake, Render, VoicePreview ].each(&:recover_stalled)
end
