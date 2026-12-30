module Webhooks
  # Sends one message, once per call. The time of the next attempt is saved before sending, so a
  # message survives a worker that dies half-way. It may then arrive twice, but it is never lost.
  class Deliver
    # The waits after each attempt. The last attempt comes about a day after the first.
    WAITS = [ 10.seconds, 1.minute, 5.minutes, 30.minutes, 2.hours, 6.hours, 16.hours ].freeze
    MAX_ATTEMPTS = WAITS.size + 1
    # Forgives small differences between clocks.
    EARLY = 1.second
    GONE = 410

    def self.call(delivery_id)
      delivery = claim(delivery_id)
      new(delivery).call if delivery
    end

    # Nil if there is nothing to send now, for example because another job is sending it.
    def self.claim(id)
      WebhookDelivery.transaction do
        delivery = WebhookDelivery.lock.find_by(id:)
        next unless delivery&.pending? && delivery.next_attempt_at <= EARLY.from_now
        next give_up(delivery, "The webhook was switched off.") unless delivery.webhook_endpoint.enabled?
        next give_up(delivery, "Sending stopped before finishing.") if delivery.attempts >= MAX_ATTEMPTS

        delivery.update!(attempts: delivery.attempts + 1, next_attempt_at: (WAITS[delivery.attempts] || 1.minute).from_now)
        delivery
      end
    end

    def self.give_up(delivery, error)
      delivery.update!(status: "failed", error:, next_attempt_at: nil, finished_at: Time.current)
      nil
    end
    private_class_method :claim, :give_up

    def initialize(delivery)
      @delivery = delivery
      @endpoint = delivery.webhook_endpoint
      @attempt = delivery.attempts
    end

    def call
      status = Post.call(url: endpoint.url, headers:, body:)
      record(status, (status.between?(200, 299) ? nil : "Answered with status #{status}."))
    rescue Post::Failed => error
      record(nil, error.message)
    end

    private

    attr_reader :delivery, :endpoint, :attempt

    def body = @body ||= delivery.payload.to_json

    def headers
      timestamp = Time.current.to_i.to_s
      { "Content-Type" => "application/json", "User-Agent" => "AudioOS-Webhooks/1", "webhook-id" => delivery.id,
        "webhook-timestamp" => timestamp, "webhook-signature" => endpoint.sign(id: delivery.id, timestamp:, body:) }
    end

    def record(response_status, error)
      WebhookDelivery.transaction do
        current = WebhookDelivery.lock.find_by(id: delivery.id)
        # The webhook was removed, or this attempt took so long that another one replaced it.
        next unless current&.pending? && current.attempts == attempt

        final = error.nil? || attempt >= MAX_ATTEMPTS || response_status == GONE
        current.update!(response_status:, error:)
        if final
          current.update!(status: error ? "failed" : "succeeded", next_attempt_at: nil, finished_at: Time.current)
          disable_endpoint(current, response_status) if error
        else
          DeliverJob.set(wait_until: current.next_attempt_at).perform_later(current.id)
        end
      end
      Rails.event.notify("audioos.webhook.#{error ? 'failed' : 'delivered'}", webhook_id: endpoint.id, delivery_id: delivery.id,
                         event: delivery.event, attempt:, response_status:)
    end

    # An endpoint that said it is gone, or that accepted nothing for a whole day, is not called again.
    def disable_endpoint(failed, response_status)
      return unless endpoint.reload.enabled?
      return endpoint.disable("gone") if response_status == GONE

      endpoint.disable("failing") unless endpoint.deliveries.exists?(status: "succeeded", finished_at: failed.created_at..)
    end
  end
end
