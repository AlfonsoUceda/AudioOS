# One paid call that returned: speech for a generation, or a plan for an agent session. Never
# changed afterwards. The cost is nil when it is not known. Only speech has characters.
class UsageRecord < ApplicationRecord
  belongs_to :workspace
  belongs_to :project
  belongs_to :generation, optional: true
  belongs_to :agent_session, optional: true

  def readonly? = persisted?
end
