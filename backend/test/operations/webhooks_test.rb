require "test_helper"

class WebhooksTest < ActiveSupport::TestCase
  setup { build_project }
  teardown { @receiver&.close }

  test "a finished generation is announced with a signature the receiver can check" do
    endpoint = listen(204, events: %w[generation.succeeded])
    generation = generate
    perform_enqueued_jobs

    message = @receiver.messages.sole
    assert_equal "/hooks?from=audioos", message.path
    assert_equal [ "generation.succeeded", { "id" => generation.id, "workspace_id" => @workspace.id, "status" => "succeeded",
                                             "segment_id" => @segment.id, "project_id" => @project.id,
                                             "asset_id" => generation.asset_id, "error" => nil } ], message.json.values_at("type", "data")
    assert_not_includes message.body, @segment.text

    # As a receiver does it, following Standard Webhooks.
    id, timestamp, signature = message.headers.values_at("webhook-id", "webhook-timestamp", "webhook-signature")
    key = Base64.strict_decode64(endpoint.secret.delete_prefix("whsec_"))
    assert_equal "v1,#{Base64.strict_encode64(OpenSSL::HMAC.digest('SHA256', key, "#{id}.#{timestamp}.#{message.body}"))}", signature
    delivery = endpoint.deliveries.sole
    assert_equal [ id, "succeeded", 1, 204, nil ], delivery.values_at(:id, :status, :attempts, :response_status, :error)
  end

  test "only the chosen events of the endpoint's own workspace are sent" do
    listen(200, events: %w[render.succeeded])
    other = listening_endpoint(create_workspace(owner: @user), WebhookEndpoint::EVENTS)
    switched_off = listening_endpoint(@workspace, WebhookEndpoint::EVENTS).tap { _1.disable("owner") }
    generate
    render = Renders::Request.call(project: @project.reload, requester: @user).render
    work_through

    assert_equal [ [ "render.succeeded", render.id, render.reload.asset_id ] ],
                 @receiver.messages.map { [ _1.json["type"], *_1.json["data"].values_at("id", "asset_id") ] }
    assert_empty other.deliveries + switched_off.deliveries
  end

  test "failures are announced, also when a worker died" do
    endpoint = listen(200)
    ScriptedProvider.install { raise AudioProviders::Error.new("Blocked", code: "content_rejected") }
    generate
    Generation.where(id: request_generation.id).update_all(status: "processing", started_at: 1.hour.ago)
    assert_equal 1, Generations::FailStalled.call
    assert_equal 0, Generations::FailStalled.call
    AudioProviders.registry = AudioProviders::Registry.new("mock" => AudioProviders::Mock.new)
    generate
    render = Renders::Request.call(project: @project.reload, requester: @user).render
    Render.claim(render.id).fail_with("processing_failed", "Broken")

    failures = endpoint.deliveries.where("event LIKE '%failed'").order(:created_at).map { [ _1.event, _1.payload["data"]["error"]["code"] ] }
    assert_equal [ %w[generation.failed content_rejected], %w[generation.failed stalled], %w[render.failed processing_failed] ], failures
  end

  test "a workflow is announced when it waits for a person and when it ends" do
    endpoint = listen(200)
    run = start_workflow([ approval_step ])
    Workflows::Advance.call(run.id)
    approval = run.approvals.sole
    assert_equal [ "workflow_run.awaiting_approval", approval.id ], last_sent(endpoint)
    Workflows::Decide.approve(approval:, user: @user)
    assert_equal [ "workflow_run.succeeded", nil ], last_sent(endpoint)

    run = start_workflow([ approval_step ])
    Workflows::Cancel.call(run:, user: @user)
    assert_equal [ "workflow_run.cancelled", nil ], last_sent(endpoint)
    assert_equal 3, endpoint.deliveries.count
  end

  test "nothing is sent for a change that was not saved" do
    endpoint = listen(200)
    Generation.transaction do
      generate
      raise ActiveRecord::Rollback
    end
    assert_empty endpoint.deliveries
  end

  test "a message is sent again until it is accepted, with the same id" do
    endpoint = listen(500, 302, 200)
    delivery = send_test(endpoint)
    Webhooks::Deliver.call(delivery.id)
    assert_equal [ "pending", 500, "Answered with status 500." ], delivery.reload.values_at(:status, :response_status, :error)
    Webhooks::Deliver.call(delivery.id) # Too early.
    assert_equal 1, @receiver.messages.size

    work_through
    assert_equal [ "succeeded", 3, 200, nil ], delivery.reload.values_at(:status, :attempts, :response_status, :error)
    assert_equal [ delivery.id ], @receiver.messages.map { _1.headers["webhook-id"] }.uniq
    assert_equal 1, @receiver.messages.map(&:body).uniq.size
    assert_equal 3, @receiver.messages.map { _1.headers["webhook-signature"] }.uniq.size
  end

  test "an endpoint that accepts nothing for a day is switched off, and its owner can start again" do
    endpoint = listen(500)
    delivery = send_test(endpoint)
    started = Time.current
    Webhooks::Deliver::MAX_ATTEMPTS.times do
      Webhooks::Deliver.call(delivery.id)
      travel_to(delivery.next_attempt_at) if delivery.reload.pending?
    end
    assert_in_delta 24.hours, Time.current - started, 2.hours
    assert_equal [ "failed", Webhooks::Deliver::MAX_ATTEMPTS ], delivery.values_at(:status, :attempts)
    assert_equal "failing", endpoint.reload.disabled_reason
    assert_equal "webhook_disabled", assert_raises(DomainError) { Webhooks::Redeliver.call(delivery:) }.code

    endpoint.enable
    @receiver.close
    @receiver = WebhookReceiver.new(200)
    endpoint.update!(url: @receiver.url)
    Webhooks::Redeliver.call(delivery: delivery.reload)
    Webhooks::Deliver.call(delivery.id)
    assert_equal [ "succeeded", 1 ], delivery.reload.values_at(:status, :attempts)
  end

  test "one lost message does not switch off an endpoint that accepts others" do
    endpoint = listen(500, 200, 500)
    lost = send_test(endpoint)
    lost.update!(attempts: Webhooks::Deliver::MAX_ATTEMPTS - 1)
    accepted = send_test(endpoint)
    2.times { Webhooks::Deliver.call(accepted.id) || accepted.reload.pending? && travel_to(accepted.next_attempt_at) }
    lost.update!(next_attempt_at: Time.current)
    Webhooks::Deliver.call(lost.id)

    assert_equal %w[succeeded failed], [ accepted, lost ].map { _1.reload.status }
    assert_predicate endpoint.reload, :enabled?
  end

  test "an endpoint that is gone is switched off at once, with what still waits for it" do
    endpoint = listen(410)
    first, second = send_test(endpoint), send_test(endpoint)
    [ first, second ].each { Webhooks::Deliver.call(_1.id) }

    assert_equal "gone", endpoint.reload.disabled_reason
    assert_equal [ [ "failed", 410 ], [ "failed", nil ] ], [ first, second ].map { _1.reload.values_at(:status, :response_status) }
    assert_equal 1, @receiver.messages.size
  end

  test "a message whose worker died is found and sent" do
    delivery = send_test(listen(200))
    Webhooks::Deliver.send(:claim, delivery.id)
    clear_enqueued_jobs
    Webhooks::WakeOverdue.call
    assert_enqueued_jobs 0
    travel 5.minutes
    Webhooks::WakeOverdue.call
    perform_enqueued_jobs
    assert_equal [ "succeeded", 2 ], delivery.reload.values_at(:status, :attempts)
  end

  test "addresses inside our network are refused when a message is sent" do
    endpoint = listen(200)
    delivery = send_test(endpoint)
    only_public do
      [ endpoint.url, "https://localhost/", "https://[::1]/" ].each do |url|
        error = assert_raises(Webhooks::Post::Failed) { Webhooks::Post.call(url:, headers: {}, body: "") }
        assert_equal "The address is not on the public internet.", error.message
      end
      Webhooks::Deliver.call(delivery.id)
    end
    assert_empty @receiver.messages
    assert_equal "The address is not on the public internet.", delivery.reload.error

    %w[10.1.2.3 172.20.0.1 192.168.1.1 169.254.169.254 100.64.0.1 0.0.0.0 224.0.0.1 ::1 :: fe80::1 fd00::1 fd20:ce::254
       ::ffff:10.0.0.1 64:ff9b::a00:1 2002:a00:1::1].each { assert_not Webhooks::Post.public?(_1), _1 }
    %w[8.8.8.8 172.32.0.1 2606:4700::1111].each { assert Webhooks::Post.public?(_1), _1 }
  end

  test "outside development only complete https addresses are accepted" do
    only_public do
      [ "http://example.com/", "https://user:secret@example.com/", "https://", "ftp://example.com", "example.com", "", "https://exa mple.com" ].each do |url|
        assert_raises(ActiveRecord::RecordInvalid, url) { listening_endpoint(@workspace, %w[render.failed], url) }
      end
      listening_endpoint(@workspace, %w[render.failed], "https://example.com:8443/hooks")
    end
  end

  test "an unreachable or silent receiver is a failure, not an error" do
    endpoint = listen(:silent)
    original = Webhooks::Post::TIME_LIMIT
    silence_warnings { Webhooks::Post.const_set(:TIME_LIMIT, 0.3) }
    assert_match(/\ANo answer/, failure_at(endpoint.url))
    assert_equal "Could not connect.", failure_at("http://127.0.0.1:1/")
  ensure
    silence_warnings { Webhooks::Post.const_set(:TIME_LIMIT, original) }
  end

  test "a receiver whose certificate nobody vouches for is not trusted" do
    @receiver = WebhookReceiver.new(200, certificate: self_signed("localhost"))
    assert_equal "The secure connection failed. Check the certificate.", failure_at(@receiver.url.sub("127.0.0.1", "localhost"))
    assert_empty @receiver.messages
  end

  test "old messages are forgotten, but not those still waiting" do
    endpoint = listen(200)
    old, waiting = send_test(endpoint), send_test(endpoint)
    Webhooks::Deliver.call(old.id)
    travel 31.days
    Webhooks::ForgetOld.call
    assert_equal [ waiting ], endpoint.deliveries.to_a
  end

  test "webhooks have a worker of their own, and no queue is left without one" do
    workers = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/queue.yml")).dig("production", "workers").map { Array(_1["queues"]) }
    Rails.application.eager_load!
    used = ActiveJob::Base.descendants.map { _1.new.queue_name }.uniq
    assert_equal used.sort, workers.flatten.sort
    assert_includes workers, [ Webhooks::DeliverJob.queue_name ]
  end

  private

  def listen(*statuses, events: WebhookEndpoint::EVENTS)
    @receiver = WebhookReceiver.new(*statuses)
    listening_endpoint(@workspace, events)
  end

  def listening_endpoint(workspace, events, url = @receiver.url) = Webhooks::Create.call(workspace:, author: @user, url:, events:)
  def send_test(endpoint) = Webhooks::SendTest.call(endpoint:)
  def last_sent(endpoint) = endpoint.deliveries.order(:created_at).last.then { [ _1.event, _1.payload["data"]["approval_id"] ] }
  def failure_at(url) = assert_raises(Webhooks::Post::Failed) { Webhooks::Post.call(url:, headers: {}, body: "") }.message

  # [ certificate, key ]
  def self_signed(name)
    key = OpenSSL::PKey::RSA.new(2048)
    certificate = OpenSSL::X509::Certificate.new
    certificate.version, certificate.serial, certificate.public_key = 2, 1, key
    certificate.subject = certificate.issuer = OpenSSL::X509::Name.new([ [ "CN", name ] ])
    certificate.not_before, certificate.not_after = 1.hour.ago, 1.hour.from_now
    certificate.add_extension(OpenSSL::X509::ExtensionFactory.new.create_extension("subjectAltName", "DNS:#{name}"))
    [ certificate.sign(key, "SHA256"), key ]
  end

  def only_public
    Rails.configuration.x.webhooks.allow_private = false
    yield
  ensure
    Rails.configuration.x.webhooks.allow_private = true
  end
end
