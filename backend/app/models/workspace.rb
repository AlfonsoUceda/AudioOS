class Workspace < ApplicationRecord
  has_many :memberships
  has_many :users, through: :memberships
  has_many :invitations
  has_many :projects
  has_many :speakers
  has_many :assets
  has_many :generations
  has_many :usage_records
  has_many :approvals
  has_many :workflows, -> { kept }

  normalizes :name, with: NORMALIZE_NAME
  validates :name, presence: true, length: { maximum: 200 }
end
