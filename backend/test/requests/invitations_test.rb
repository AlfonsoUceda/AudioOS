require "test_helper"

class InvitationsTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_user
    @workspace = create_workspace(owner: @user)
    @headers = auth(@user)
    @base = "/workspaces/#{@workspace.id}"
  end

  test "someone new joins with a link, once" do
    invitation = invite(" Vera@Example.com ", "viewer")
    assert_equal [ "vera@example.com", "viewer" ], invitation.values_at("email", "role")
    assert_equal [ invitation.except("token") ], call(:get, "#{@base}/invitations")
    assert_not_includes Invitation.sole.attributes.values.map(&:to_s), invitation["token"]

    @headers = {}
    [ [ :get, "#{@base}/invitations" ], [ :post, "#{@base}/invitations" ], [ :delete, "/invitations/#{invitation['id']}" ],
      [ :get, "#{@base}/memberships" ] ].each { |verb, path| call(verb, path, nil, 401) }
    assert_equal [ "Studio", "Dana", "vera@example.com", "viewer", false ],
                 lookup(invitation).values_at("workspace_name", "invited_by", "email", "role", "has_account")
    accept(invitation, status: 422)
    assert_equal "validation_failed", error_code
    joined = accept(invitation, name: "Vera")
    accept(invitation, name: "Eve", status: 404)
    assert_equal "invitation_invalid", error_code

    @headers = { "Authorization" => "Bearer #{joined['token']}" }
    workspace = call(:get, "/workspaces").sole
    assert_equal [ @workspace.id, false, false ], workspace.values_at("id", "can_edit", "can_manage")
    assert_empty @workspace.invitations.pending
  end

  test "someone with an account must sign in to it" do
    other = create_user("Tom")
    invitation = invite(other.email, "editor")

    @headers = {}
    assert lookup(invitation)["has_account"]
    accept(invitation, name: "Eve", status: 409)
    assert_equal "sign_in_required", error_code
    @headers = auth(create_user("Eve"))
    accept(invitation, status: 403)
    assert_equal "invitation_for_someone_else", error_code
    @headers = { "Authorization" => "Bearer wrong" }
    accept(invitation, status: 401)

    @headers = auth(other)
    assert_equal({ "workspace_id" => @workspace.id, "token" => nil }, accept(invitation))
    assert_equal "editor", @workspace.memberships.find_by!(user: other).role
  end

  test "expired, cancelled, replaced and invented links do not work" do
    cancelled, replaced, expired = %w[a b c].map { invite("#{_1}@example.com", "viewer") }
    call(:delete, "/invitations/#{cancelled['id']}", nil, 204)
    current = invite("B@example.com", "editor")
    invented = { "token" => "aoi_nothing" }
    @headers = {}

    [ cancelled, replaced, invented, { "token" => nil } ].each { |link| accept(link, name: "Eve", status: 404) }
    travel(8.days) { accept(expired, name: "Eve", status: 404) }
    call(:post, "/invitations/lookup", {}, 400)
    assert_equal "editor", lookup(current)["role"]
    assert_equal 1, User.count
  end

  test "a link cannot make an owner, and members are not invited again" do
    [ [ "x@example.com", "owner" ], [ "nonsense", "viewer" ] ].each do |email, role|
      call(:post, "#{@base}/invitations", { invitation: { email:, role: } }, 422)
    end
    call(:post, "#{@base}/invitations", { invitation: { email: @user.email, role: "viewer" } }, 409)
    assert_equal "already_member", error_code
  end

  test "the owner changes roles and removes people, but stays" do
    tom = create_user("Tom")
    member = "/memberships/#{@workspace.memberships.create!(user: tom, role: 'viewer').id}"
    own = "/memberships/#{@workspace.memberships.find_by!(user: @user).id}"
    assert_equal [ [ "Dana", "owner" ], [ "Tom", "viewer" ] ], call(:get, "#{@base}/memberships").map { _1.values_at("name", "role") }

    assert_equal "editor", call(:patch, member, { membership: { role: "editor" } })["role"]
    call(:patch, member, { membership: { role: "owner" } }, 422)
    call(:patch, own, { membership: { role: "viewer" } }, 422)
    call(:delete, own, nil, 422)

    @headers = auth(tom)
    [ [ :get, "#{@base}/memberships" ], [ :get, "#{@base}/invitations" ], [ :delete, member ] ].each { |verb, path| call(verb, path, nil, 403) }
    call(:patch, member, { membership: { role: "viewer" } }, 403)
    call(:post, "#{@base}/invitations", { invitation: { email: "x@example.com", role: "viewer" } }, 403)

    @headers = auth(@user)
    call(:delete, member, nil, 204)
    @headers = auth(tom)
    call(:get, @base, nil, 404)
  end

  private

  def invite(email, role) = call(:post, "#{@base}/invitations", { invitation: { email:, role: } }, 201)
  def lookup(invitation) = call(:post, "/invitations/lookup", { invitation: invitation.slice("token") })

  def accept(invitation, name: nil, status: 200)
    call(:post, "/invitations/accept", { invitation: { token: invitation["token"], name: } }, status)
  end
end
