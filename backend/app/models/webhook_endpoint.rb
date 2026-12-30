# An address of another application that wants to know when something happens in a workspace.
class WebhookEndpoint < ApplicationRecord
  EVENTS = %w[
    generation.succeeded generation.failed render.succeeded render.failed
    workflow_run.awaiting_approval workflow_run.succeeded workflow_run.failed workflow_run.rejected workflow_run.cancelled
  ].freeze
  SECRET_PREFIX = "whsec_"

  belongs_to :workspace
  belongs_to :created_by, class_name: "User"
  has_many :deliveries, class_name: "WebhookDelivery"

  normalizes :url, with: NORMALIZE_NAME
  normalizes :events, with: -> { _1.uniq }
  validates :url, length: { maximum: 2_000 }
  validate :url_can_be_called
  validates :events, presence: { message: "must name at least one event" }
  validate { errors.add(:events, "must be some of: #{EVENTS.join(', ')}") if (events.to_a - EVENTS).any? }

  scope :enabled, -> { where(disabled_at: nil) }

  def enabled? = disabled_at.nil?

  # reason: "owner" when a person switched it off, "failing" or "gone" when deliveries did.
  def disable(reason) = update!(disabled_at: Time.current, disabled_reason: reason)
  def enable = update!(disabled_at: nil, disabled_reason: nil)

  # Derived from the application's secret key, so the database holds nothing that could sign a message.
  def secret = SECRET_PREFIX + Base64.strict_encode64(signing_key)

  # The signature of Standard Webhooks, so receivers can verify it with existing libraries.
  def sign(id:, timestamp:, body:)
    "v1,#{Base64.strict_encode64(OpenSSL::HMAC.digest('SHA256', signing_key, "#{id}.#{timestamp}.#{body}"))}"
  end

  private

  def signing_key
    OpenSSL::HMAC.digest("SHA256", Rails.application.key_generator.generate_key("webhook endpoints", 32), id)
  end

  def url_can_be_called
    uri = URI.parse(url.to_s)
    allowed = Rails.configuration.x.webhooks.allow_private ? [ URI::HTTP, URI::HTTPS ] : [ URI::HTTPS ]
    return if uri.class.in?(allowed) && uri.hostname.present? && uri.userinfo.nil?

    errors.add(:url, "must be a complete https address without a user name")
  rescue URI::InvalidURIError
    errors.add(:url, "is not a valid address")
  end
end
