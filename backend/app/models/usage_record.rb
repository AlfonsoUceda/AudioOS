# One paid call that returned: speech for a generation, a preview of a voice, or a
# plan for an agent session. Never
# changed afterwards. The cost is nil when it is not known. Only the plan has no characters,
# and only the preview has no project.
class UsageRecord < ApplicationRecord
  belongs_to :workspace
  belongs_to :project, optional: true
  belongs_to :generation, optional: true
  belongs_to :agent_session, optional: true
  belongs_to :voice_preview, optional: true

  def readonly? = persisted?
end
