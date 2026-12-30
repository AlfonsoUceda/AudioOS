module ApiKeys
  # Makes a key that lets another application use one workspace. Returns [ key, token ]. The token
  # cannot be read again.
  class Create
    MAX_PER_WORKSPACE = 20

    # expires_on: the last day the key works, in UTC, or nil for a key that works until it is revoked.
    def self.call(workspace:, author:, name:, role:, expires_on: nil)
      workspace.with_lock do
        if workspace.api_keys.active.count >= MAX_PER_WORKSPACE
          raise DomainError.new("too_many_api_keys", "A workspace can have #{MAX_PER_WORKSPACE} keys. Revoke one you no longer use.")
        end

        ApiToken.issue!(user: author, workspace:, name: name.to_s, role: role.to_s, expires_at: expiry(expires_on))
      end
    end

    def self.expiry(date)
      return if date.blank?

      Date.iso8601(date.to_s).end_of_day.tap { |time| raise Date::Error if time.past? || time.year > 9999 }
    rescue Date::Error
      raise DomainError.new("invalid_expiry", "The last day must be a date like 2027-06-30 that has not passed.")
    end
    private_class_method :expiry
  end
end
