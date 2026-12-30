module Memberships
  # Changes a member's role, or takes the member out when the role is nil. The owner stays.
  class Change
    def self.call(membership:, role:)
      if membership.can_manage?
        raise DomainError.new("owner_required", "The owner cannot be changed or removed.")
      end
      return membership.destroy! if role.nil?

      unless role.in?(Membership::ASSIGNABLE_ROLES)
        raise DomainError.new("invalid_role", "The role must be one of: #{Membership::ASSIGNABLE_ROLES.join(', ')}.")
      end
      membership.update!(role:)
      membership
    end
  end
end
