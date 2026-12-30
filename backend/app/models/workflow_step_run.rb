class WorkflowStepRun < ApplicationRecord
  STATUSES = %w[pending running awaiting_approval succeeded skipped failed rejected cancelled].freeze
  UNFINISHED = %w[pending running awaiting_approval].freeze

  belongs_to :workflow_run
  has_many :approvals

  attr_readonly :workflow_run_id, :position, :operation, :params, :condition, :on_failure, :retries

  validates :status, inclusion: { in: STATUSES }
  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  def unfinished? = status.in?(UNFINISHED)
end
