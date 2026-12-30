class Workspace < ApplicationRecord
  has_many :memberships
  has_many :users, through: :memberships
  has_many :invitations
  has_many :api_keys, class_name: "ApiToken"
  has_many :webhook_endpoints
  has_many :projects
  has_many :speakers
  has_many :pronunciations
  has_many :voice_previews
  has_many :assets
  has_many :generations
  has_many :usage_records
  has_many :approvals
  has_many :workflows, -> { kept }

  normalizes :name, with: NORMALIZE_NAME
  validates :name, presence: true, length: { maximum: 200 }
  validates :monthly_limit_micros, numericality: { only_integer: true, in: 0..1_000_000_000_000 }, allow_nil: true
end
