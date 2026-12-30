require "test_helper"

class ApiKeysTest < ActionDispatch::IntegrationTest
  setup do
    build_project
    @headers = auth(@user)
    @base = "/workspaces/#{@workspace.id}"
  end

  test "a key works only in its workspace, until it is revoked" do
    elsewhere = create_workspace(owner: @user)
    key = create_key("editor")
    assert_equal [ key.except("token") ], call(:get, "#{@base}/api_keys")
    assert_not_includes ApiToken.last.attributes.values.map(&:to_s), key["token"]
    owner = @headers

    use(key)
    assert_equal [ [ @workspace.id, true, false ] ], call(:get, "/workspaces").map { _1.values_at("id", "can_edit", "can_manage") }
    call(:get, "/workspaces/#{elsewhere.id}", nil, 404)
    call(:get, "/workspaces/#{elsewhere.id}/projects", nil, 404)
    call(:patch, "/segments/#{@segment.id}", { segment: { text: "From an app" } })
    generation = call(:post, "/segments/#{@segment.id}/generations", {}, 202)
    assert_equal @user, Generation.find(generation["id"]).requested_by

    @headers = owner
    assert_not_nil call(:get, "#{@base}/api_keys").sole["last_used_at"]
    call(:delete, "/api_keys/#{key['id']}", nil, 204)
    assert_empty call(:get, "#{@base}/api_keys")
    use(key)
    call(:get, "/workspaces", nil, 401)
  end

  test "a key cannot manage the workspace or decide for a person" do
    run = start_workflow([ approval_step ])
    Workflows::Advance.call(run.id)
    approval = "/approvals/#{run.approvals.sole.id}"
    agent = "/agent_sessions/#{Agents::Request.call(project: @project, requester: @user, instruction: 'Hi').id}"
    membership = @workspace.memberships.sole
    invitation = Invitations::Create.call(workspace: create_workspace, author: create_user, email: @user.email, role: "editor").last
    key = create_key("editor")
    use(key)

    [ [ :patch, @base, { workspace: { monthly_limit_micros: nil } } ], [ :get, "#{@base}/memberships" ],
      [ :delete, "/memberships/#{membership.id}" ], [ :get, "#{@base}/invitations" ], [ :get, "#{@base}/api_keys" ],
      [ :post, "#{@base}/api_keys", { api_key: { name: "More", role: "editor" } } ],
      [ :delete, "/api_keys/#{key['id']}" ] ].each do |verb, path, body|
      call(verb, path, body, 403)
      assert_equal "forbidden", error_code, path
    end
    [ [ "/workspaces", { workspace: { name: "New" } } ], [ "#{approval}/approve" ], [ "#{approval}/reject" ],
      [ "#{agent}/approve" ], [ "#{agent}/reject" ],
      [ "/invitations/accept", { invitation: { token: invitation } } ] ].each do |path, body|
      call(:post, path, body || {}, 403)
      assert_equal "person_required", error_code, path
    end
  end

  test "a read-only key cannot change anything" do
    use(create_key("viewer"))
    assert_equal [ false ], call(:get, "/workspaces").pluck("can_edit")
    assert_equal false, call(:get, "/projects/#{@project.id}")["can_edit"]
    call(:patch, "/segments/#{@segment.id}", { segment: { text: "No" } }, 403)
    call(:post, "/segments/#{@segment.id}/generations", {}, 403)
  end

  test "only the owner manages keys, and input is checked" do
    [ { name: "", role: "editor" }, { name: "x", role: "owner" }, { name: "x" },
      { name: "x", role: "viewer", expires_on: "soon" }, { name: "x", role: "viewer", expires_on: "2020-01-01" } ].each do |api_key|
      call(:post, "#{@base}/api_keys", { api_key: }, 422)
    end
    key = create_key("viewer", expires_on: 2.days.from_now.utc.to_date.iso8601)
    editor = create_user("Tom")
    @workspace.memberships.create!(user: editor, role: "editor")

    owner, @headers = @headers, auth(editor)
    call(:get, "#{@base}/api_keys", nil, 403)
    call(:post, "#{@base}/api_keys", { api_key: { name: "x", role: "viewer" } }, 403)
    call(:delete, "/api_keys/#{key['id']}", nil, 403)
    @headers = auth(create_user("Eve"))
    call(:delete, "/api_keys/#{key['id']}", nil, 404)

    @headers = owner
    personal = @user.api_tokens.where(workspace_id: nil).first
    call(:delete, "/api_keys/#{personal.id}", nil, 404)
    use(key)
    call(:get, "/workspaces")
    travel(4.days) { call(:get, "/workspaces", nil, 401) }

    @headers = owner
    (ApiKeys::Create::MAX_PER_WORKSPACE - 1).times { create_key("viewer") }
    call(:post, "#{@base}/api_keys", { api_key: { name: "x", role: "viewer" } }, 422)
    assert_equal "too_many_api_keys", error_code
  end

  test "lists say whether there is more" do
    2.times { |n| Projects::Create.call(workspace: @workspace, author: @user, name: "Extra #{n}") }
    pages = [ 1, 2 ].map do |page|
      assert_equal page == 1 ? 2 : 1, call(:get, "#{@base}/projects?per_page=2&page=#{page}").size
      response.parsed_body["meta"]
    end
    assert_equal [ { "page" => 1, "per_page" => 2, "has_more" => true }, { "page" => 2, "per_page" => 2, "has_more" => false } ], pages
    call(:get, "/projects/#{@project.id}")
    assert_not response.parsed_body.key?("meta")
  end

  test "each key has its own rate limit" do
    counts = Hash.new(0)
    cache = ActionController::Base.cache_store # Remembers nothing in tests.
    cache.define_singleton_method(:increment) { |name, amount = 1, **| counts[name] += amount }
    limited, other = create_key("viewer"), create_key("viewer")
    owner = @headers
    use(limited)
    call(:get, "/workspaces")
    counts.transform_values! { 600 }
    call(:get, "/workspaces", nil, 429)
    assert_equal [ "rate_limited", "60" ], [ error_code, response.headers["Retry-After"] ]

    use(other)
    call(:get, "/workspaces")
    @headers = owner
    call(:get, "/workspaces")
  ensure
    cache.singleton_class.remove_method(:increment)
  end

  private

  def create_key(role, **options)
    call(:post, "#{@base}/api_keys", { api_key: { name: "Client portal", role:, **options } }, 201)
  end

  def use(key) = @headers = { "Authorization" => "Bearer #{key['token']}" }
end
