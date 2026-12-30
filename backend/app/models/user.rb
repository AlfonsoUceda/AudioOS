class User < ApplicationRecord
  NORMALIZE_EMAIL = -> { _1.strip.downcase }

  has_many :memberships
  has_many :workspaces, through: :memberships
  has_many :api_tokens

  normalizes :email, with: NORMALIZE_EMAIL
  normalizes :name, with: NORMALIZE_NAME
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true
  validates :name, presence: true, length: { maximum: 200 }
end
