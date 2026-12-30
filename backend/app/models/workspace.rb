class Workspace < ApplicationRecord
  has_many :memberships
  has_many :users, through: :memberships
  has_many :projects
  has_many :speakers
  has_many :assets
  has_many :generations

  normalizes :name, with: NORMALIZE_NAME
  validates :name, presence: true, length: { maximum: 200 }
end
