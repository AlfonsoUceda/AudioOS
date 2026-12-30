module Webhooks
  class Create
    MAX_PER_WORKSPACE = 10

    def self.call(workspace:, author:, url:, events:)
      workspace.with_lock do
        if workspace.webhook_endpoints.count >= MAX_PER_WORKSPACE
          raise DomainError.new("too_many_webhooks", "A workspace can have #{MAX_PER_WORKSPACE} webhooks. Remove one first.")
        end

        workspace.webhook_endpoints.create!(created_by: author, url: url.to_s, events: Array(events).map(&:to_s))
      end
    end
  end
end
