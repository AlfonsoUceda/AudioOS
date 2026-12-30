class RecoverStalledWorkJob < ApplicationJob
  def perform = [ ProcessedTake, Render ].each(&:recover_stalled)
end
