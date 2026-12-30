module Workspaces
  # Sets the most a workspace may spend in a calendar month, or removes the limit when it is nil.
  class SetSpendingLimit
    def self.call(workspace:, micros:)
      workspace.update!(monthly_limit_micros: micros)
      Rails.event.notify("audioos.workspace.spending_limit_changed", workspace_id: workspace.id, limit_micros: workspace.monthly_limit_micros)
      workspace
    end
  end
end
