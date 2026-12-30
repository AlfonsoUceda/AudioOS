module Assets
  class CleanupJob < ApplicationJob
    def perform = Cleanup.enabled? && Cleanup.call
  end
end
