module AudioProviders
  # A failure worth retrying: timeouts, rate limits, provider outages.
  class TransientError < Error
    def initialize(message, code: "provider_unavailable") = super
  end
end
