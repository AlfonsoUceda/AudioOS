# A link that lets one person join a workspace, once. Only a digest of its token is stored. AudioOS
# sends no email: the owner passes the link on.
class Invitation < ApplicationRecord
  PREFIX = "aoi_"
  VALID_FOR = 7.days

  belongs_to :workspace
  belongs_to :invited_by, class_name: "User"

  normalizes :email, with: User::NORMALIZE_EMAIL
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }
  validates :role, inclusion: { in: Membership::ASSIGNABLE_ROLES }

  # Neither used nor cancelled. It may have expired.
  scope :pending, -> { where(accepted_at: nil, revoked_at: nil) }

  def self.find_open!(plaintext)
    pending.where(expires_at: Time.current..).find_by(token_digest: ApiToken.digest(plaintext.to_s)) ||
      raise(DomainError.new("invitation_invalid", "This link has expired, was cancelled or was already used. Ask for a new one.",
                            status: :not_found))
  end

  def invitee = User.find_by(email:)
end
