# One execution of a workflow on a project. Its steps are copies, so later changes to the workflow
# do not affect it. A project has at most one active run.
class WorkflowRun < ApplicationRecord
  STATUSES = %w[running awaiting_approval succeeded failed rejected cancelled].freeze
  ACTIVE = %w[running awaiting_approval].freeze

  belongs_to :workspace
  belongs_to :project
  belongs_to :workflow
  belongs_to :requested_by, class_name: "User"
  belongs_to :cancelled_by, class_name: "User", optional: true
  has_many :steps, -> { order(:position) }, class_name: "WorkflowStepRun", inverse_of: :workflow_run
  has_many :approvals, through: :steps

  attr_readonly :workspace_id, :project_id, :workflow_id, :workflow_version, :requested_by_id

  validates :status, inclusion: { in: STATUSES }
  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  def active? = status.in?(ACTIVE)
end
