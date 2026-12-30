module Invitations
  # Makes a link for one email address. An earlier open link for the same address stops working.
  # Returns [ invitation, token ]. The token cannot be read again.
  class Create
    def self.call(workspace:, author:, email:, role:)
      token = Invitation::PREFIX + SecureRandom.urlsafe_base64(32)
      invitation = workspace.invitations.new(invited_by: author, email: email.to_s, role: role.to_s, token_digest: ApiToken.digest(token),
                                             expires_at: Invitation::VALID_FOR.from_now)
      invitation.validate!
      workspace.with_lock do
        if workspace.users.exists?(email: invitation.email)
          raise DomainError.new("already_member", "#{invitation.email} is already in this workspace.", status: :conflict)
        end

        workspace.invitations.pending.where(email: invitation.email).update_all(revoked_at: Time.current)
        invitation.save!
      end
      [ invitation, token ]
    end
  end
end
