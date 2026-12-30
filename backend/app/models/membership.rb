class Membership < ApplicationRecord
  ROLES = %w[owner editor viewer].freeze
  ASSIGNABLE_ROLES = %w[editor viewer].freeze
  EDITING_ROLES = %w[owner editor].freeze

  belongs_to :workspace
  belongs_to :user

  validates :role, inclusion: { in: ROLES }
  validates :user_id, uniqueness: { scope: :workspace_id }

  def can_edit? = role.in?(EDITING_ROLES)
  def can_manage? = role == "owner"
end
