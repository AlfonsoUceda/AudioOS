# A question to a person that a workflow run waits for: a review of the project, or the cost of a step.
class Approval < ApplicationRecord
  STATUSES = %w[pending approved rejected outdated cancelled].freeze

  belongs_to :workspace
  belongs_to :project
  belongs_to :workflow_step_run
  belongs_to :decided_by, class_name: "User", optional: true

  attr_readonly :workspace_id, :project_id, :workflow_step_run_id, :kind, :message, :estimate, :scope, :revision_number

  normalizes :note, with: NORMALIZE_TEXT
  validates :status, inclusion: { in: STATUSES }
  validates :note, length: { maximum: 2_000 }
  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }
end
