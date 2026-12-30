require "test_helper"

class WebhooksRequestTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_user
    @workspace = create_workspace(owner: @user)
    @headers = auth(@user)
    @base = "/workspaces/#{@workspace.id}/webhooks"
    @receiver = WebhookReceiver.new(200)
  end

  teardown { @receiver.close }

  test "an owner connects an address, tries it and sees what was sent" do
    webhook = create_webhook
    assert webhook["secret"].start_with?("whsec_")
    path = "/webhooks/#{webhook['id']}"
    webhook = webhook.except("secret")
    assert_equal [ true, nil, %w[render.succeeded] ], webhook.values_at("enabled", "disabled_reason", "events")
    assert_equal [ [ webhook ], webhook ], [ call(:get, @base), call(:get, path) ]

    sent = call(:post, "#{path}/test", {}, 202)
    assert_equal [ "webhook.test", "pending" ], sent.values_at("event", "status")
    perform_enqueued_jobs
    delivery = call(:get, "#{path}/deliveries").sole
    assert_equal [ sent["id"], "succeeded", 200 ], delivery.values_at("id", "status", "response_status")
    call(:post, "/webhook_deliveries/#{sent['id']}/retry", {}, 202)
    perform_enqueued_jobs
    assert_equal 2, @receiver.messages.size

    call(:delete, path, nil, 204)
    call(:get, path, nil, 404)
    assert_equal 0, WebhookDelivery.count
  end

  test "a webhook can be changed and switched off" do
    path = "/webhooks/#{create_webhook['id']}"
    assert_equal %w[render.failed], call(:patch, path, { webhook: { events: %w[render.failed render.failed] } })["events"]
    assert_equal [ false, "owner" ], call(:patch, path, { webhook: { enabled: false } }).values_at("enabled", "disabled_reason")
    call(:post, "#{path}/test", {}, 409)
    assert_equal "webhook_disabled", error_code
    assert call(:patch, path, { webhook: { enabled: true } })["enabled"]
    [ { events: [] }, { events: %w[project.exploded] }, { url: "nowhere" }, { url: nil } ].each { call(:patch, path, { webhook: _1 }, 422) }
    call(:patch, path, {}, 400)
  end

  test "a workspace has a limited number of webhooks" do
    Webhooks::Create::MAX_PER_WORKSPACE.times { create_webhook }
    call(:post, @base, { webhook: { url: @receiver.url, events: %w[render.failed] } }, 422)
    assert_equal "too_many_webhooks", error_code
  end

  test "only the owner manages webhooks" do
    path = "/webhooks/#{create_webhook['id']}"
    delivery = call(:post, "#{path}/test", {}, 202)
    requests = [ [ :get, @base ], [ :post, @base ], [ :get, path ], [ :patch, path ], [ :delete, path ], [ :post, "#{path}/test" ],
                 [ :get, "#{path}/deliveries" ], [ :post, "/webhook_deliveries/#{delivery['id']}/retry" ] ]
    editor = create_user("Tom")
    @workspace.memberships.create!(user: editor, role: "editor")
    _, key = ApiKeys::Create.call(workspace: @workspace, author: @user, name: "App", role: "editor")

    { auth(editor) => 403, { "Authorization" => "Bearer #{key}" } => 403, auth(create_user("Eve")) => 404 }.each do |headers, status|
      @headers = headers
      requests.each { |verb, address| call(verb, address, {}, status) }
    end
  end

  private

  def create_webhook = call(:post, @base, { webhook: { url: @receiver.url, events: %w[render.succeeded] } }, 201)
end
