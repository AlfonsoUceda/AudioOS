# One request to the agent: the instruction, the plan made for it, and what a person decided.
class AgentSession < ApplicationRecord
  STATUSES = %w[planning answered awaiting_approval applied rejected outdated failed].freeze

  belongs_to :project
  belongs_to :requested_by, class_name: "User"
  belongs_to :decided_by, class_name: "User", optional: true
  belongs_to :focus_segment, class_name: "Segment", optional: true

  attr_readonly :project_id, :requested_by_id, :instruction, :planner, :planner_version

  normalizes :instruction, with: NORMALIZE_NAME
  validates :instruction, presence: true, length: { maximum: 2_000 }
  validates :status, inclusion: { in: STATUSES }
  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }
end
