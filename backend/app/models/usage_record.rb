# One provider call that returned audio, and so may have been charged. Never changed afterwards.
# The cost is nil when the provider does not report one.
class UsageRecord < ApplicationRecord
  belongs_to :workspace
  belongs_to :project
  belongs_to :generation

  def readonly? = persisted?
end
