# A bearer credential for a user. Only a digest is stored; the plaintext is shown once.
#
# With a workspace it is an API key, for another application. It acts for the user who made it, but
# only in that workspace, with at most its own role, and never where a person must decide.
class ApiToken < ApplicationRecord
  PREFIX = "aos_"

  # Enough to see whether a key is in use, without a write on every request.
  LAST_USED_PRECISION = 5.minutes

  belongs_to :user
  belongs_to :workspace, optional: true

  normalizes :name, with: NORMALIZE_NAME
  validates :token_digest, presence: true
  validates :name, presence: true, length: { maximum: 200 }
  validates :role, inclusion: { in: Membership::ASSIGNABLE_ROLES }, if: :key?

  scope :active, -> { where(revoked_at: nil).and(where(expires_at: nil).or(where(expires_at: Time.current..))) }

  # Returns [record, plaintext].
  def self.issue!(user:, name:, expires_at: nil, workspace: nil, role: nil)
    plaintext = PREFIX + SecureRandom.urlsafe_base64(32)
    [ create!(user:, name:, expires_at:, workspace:, role:, token_digest: digest(plaintext)), plaintext ]
  end

  # Accepts a token made elsewhere, so it never has to appear in this process's output. Safe to repeat.
  def self.register!(user:, name:, plaintext:)
    unless plaintext.match?(/\A#{PREFIX}[A-Za-z0-9_-]{43,}\z/)
      raise ArgumentError, "A token needs the prefix #{PREFIX} and at least 43 random characters."
    end

    user.api_tokens.create_with(name:).find_or_create_by!(token_digest: digest(plaintext))
  end

  def self.authenticate(plaintext)
    active.includes(:user).find_by(token_digest: digest(plaintext))
  end

  # Tokens carry 256 bits of entropy, so a fast hash is enough.
  def self.digest(plaintext) = Digest::SHA256.hexdigest(plaintext)

  def key? = workspace_id.present?

  # The memberships this token can use.
  def memberships = key? ? user.memberships.where(workspace_id:) : user.memberships

  # What the user may do in a workspace through this token.
  def access(membership) = key? ? membership.capped_at(role) : membership

  def used!
    now = Time.current
    return if last_used_at && last_used_at > now - LAST_USED_PRECISION

    update_columns(last_used_at: now)
  end
end
