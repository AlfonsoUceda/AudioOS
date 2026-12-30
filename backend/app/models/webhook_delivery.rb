# One message to one endpoint, and how sending it went. Its id is the message's id, which stays
# the same when it is sent again.
class WebhookDelivery < ApplicationRecord
  STATUSES = %w[pending succeeded failed].freeze

  belongs_to :webhook_endpoint

  attr_readonly :webhook_endpoint_id, :event, :payload

  validates :status, inclusion: { in: STATUSES }
  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  # Writes the message together with its job, in the caller's transaction.
  def self.queue!(endpoint, event, data)
    now = Time.current
    create!(webhook_endpoint: endpoint, event:, payload: { type: event, timestamp: now.iso8601(3), data: }, next_attempt_at: now)
      .tap { Webhooks::DeliverJob.perform_later(_1.id) }
  end
end
