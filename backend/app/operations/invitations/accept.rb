module Invitations
  # Uses an invitation. Someone new gets an account and a token to sign in with. Someone who has an
  # account must be signed in to it: the link alone never gives access to an existing account.
  class Accept
    Result = Data.define(:workspace, :token)

    # user: who is signed in, or nil. name: for a new account.
    def self.call(token:, user: nil, name: nil)
      invitation = Invitation.find_open!(token)
      invitation.with_lock do
        Invitation.find_open!(token) # It may have been used or cancelled while this waited.
        check_account(invitation, user)
        plaintext = nil
        unless user
          user = User.create!(email: invitation.email, name: name.to_s)
          plaintext = ApiToken.issue!(user:, name: "invitation").last
        end
        invitation.workspace.memberships.create_with(role: invitation.role).find_or_create_by!(user:)
        invitation.update!(accepted_at: Time.current)
        Result.new(workspace: invitation.workspace, token: plaintext)
      end
    end

    def self.check_account(invitation, user)
      if user && user.email != invitation.email
        raise DomainError.new("invitation_for_someone_else",
                              "This invitation is for #{invitation.email}, and you are signed in as #{user.email}.", status: :forbidden)
      elsif user.nil? && invitation.invitee
        raise DomainError.new("sign_in_required", "#{invitation.email} already has an account. Sign in to join.", status: :conflict)
      end
    end
    private_class_method :check_account
  end
end
