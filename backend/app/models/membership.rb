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

  # The same membership with no more rights than `limit`. Only for checking rights, never saved.
  def capped_at(limit)
    capped = ROLES[[ ROLES.index(role), ROLES.index(limit) ].max]
    self.class.new(workspace:, user:, role: capped).tap(&:readonly!)
  end
end
