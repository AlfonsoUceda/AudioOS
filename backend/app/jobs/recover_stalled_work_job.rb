class RecoverStalledWorkJob < ApplicationJob
  def perform = ProcessedTake.recover_stalled
end
