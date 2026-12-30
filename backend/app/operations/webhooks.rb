module Webhooks
  def self.ensure_enabled!(endpoint)
    return if endpoint.enabled?

    raise DomainError.new("webhook_disabled", "This webhook is switched off. Switch it on first.", status: :conflict)
  end
end
