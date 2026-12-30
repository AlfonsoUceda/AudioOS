class User < ApplicationRecord
  has_many :memberships
  has_many :workspaces, through: :memberships
  has_many :api_tokens

  normalizes :email, with: -> { _1.strip.downcase }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true
  validates :name, presence: true
end
