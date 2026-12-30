require "test_helper"

class ApiTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_user
    @headers = auth(@user)
  end

  test "the complete flow, from an empty account to downloaded audio" do
    workspace = call(:post, "/workspaces", { workspace: { name: "North Studio" } }, 201)
    speaker = call(:post, "/workspaces/#{workspace['id']}/speakers",
                   { speaker: { name: "Ana", voices: [ { provider: "mock", voice_id: "mock-tenor" } ] } }, 201)
    project = call(:post, "/workspaces/#{workspace['id']}/projects", { project: { name: "Radio spot" } }, 201)
    track = call(:post, "/projects/#{project['id']}/tracks", { track: { name: "Voice" } }, 201)
    segment = call(:post, "/tracks/#{track['id']}/segments",
                   { segment: { text: "Welcome to the show", speaker_id: speaker["id"] } }, 201)
    assert_equal "missing", segment["audio_status"]

    generation = call(:post, "/segments/#{segment['id']}/generations", {}, 202, "Idempotency-Key" => "take-1")
    assert_equal "queued", generation["status"]
    assert_equal generation["id"],
                 call(:post, "/segments/#{segment['id']}/generations", {}, 200, "Idempotency-Key" => "take-1")["id"]

    perform_enqueued_jobs
    generation = call(:get, "/generations/#{generation['id']}")
    assert_equal "succeeded", generation["status"]

    asset = call(:get, "/assets/#{generation['asset_id']}")
    assert_equal "mock-tenor", asset["provenance"]["voice_id"]

    get asset["download_path"], headers: @headers
    assert_response :redirect
    signed_url = response.location
    get signed_url
    assert_response :ok
    assert_equal asset["sha256"], Digest::SHA256.hexdigest(response.body)

    travel 6.minutes do
      get signed_url
      assert_response :not_found
    end

    content = call(:get, "/projects/#{project['id']}")
    assert_equal [ true, true ], [ workspace["can_edit"], content["can_edit"] ]
    assert_equal asset["id"], content["tracks"][0]["segments"][0]["asset_id"]
    assert_equal 4, content["revision"]
  end

  test "revisions can be listed, compared and restored" do
    build_project(text: "One")
    @headers = auth(@user)
    call(:patch, "/segments/#{@segment.id}", { segment: { text: "Two" } })

    base = "/projects/#{@project.id}/revisions"
    assert_equal [ 4, 3, 2, 1 ], call(:get, base).pluck("number")
    assert_equal({ "from" => "One", "to" => "Two" },
                 call(:get, "#{base}/compare?from=3&to=4")["segments"]["changed"][0]["fields"]["text"])
    restored = call(:post, "#{base}/3/restore")
    assert_equal "One", restored["tracks"][0]["segments"][0]["text"]
    assert_equal 5, restored["revision"]
  end

  test "a segment reports its latest attempt separately from the audio in use" do
    build_project
    @headers = auth(@user)
    good = generate
    ScriptedProvider.install { raise AudioProviders::Error.new("Blocked", code: "content_rejected") }
    generate

    segment = call(:get, "/projects/#{@project.id}")["tracks"][0]["segments"][0]
    assert_equal good.asset_id, segment["asset_id"]
    assert_equal [ "failed", "content_rejected" ], segment["latest_generation"].then { [ _1["status"], _1["error"]["code"] ] }
    assert_equal segment, call(:get, "/segments/#{@segment.id}")
  end

  test "a segment plays its audio with its effects" do
    build_project
    @headers = auth(@user)
    path = "/segments/#{@segment.id}"
    assert_equal "missing", call(:get, path)["playback"]["status"]
    source = generate.asset
    assert_equal [ "ready", source.id, source.duration_ms ],
                 call(:get, path)["playback"].values_at("status", "asset_id", "duration_ms")

    segment = call(:put, "#{path}/effects", { effects: [ { type: "speed", params: { factor: 2 } }, { type: "gain" } ] })
    assert_equal [ { "type" => "speed", "params" => { "factor" => 2.0 } }, { "type" => "gain", "params" => { "db" => 3.0 } } ],
                 segment["effects"]
    assert_equal [ "processing", nil ], segment["playback"].values_at("status", "asset_id")

    perform_enqueued_jobs
    segment = call(:get, "/projects/#{@project.id}")["tracks"][0]["segments"][0]
    assert_equal [ "ready", source.id ], [ segment["playback"]["status"], segment["asset_id"] ]
    assert_operator segment["playback"]["duration_ms"], :<, source.duration_ms
    assert_equal "processed_speech", call(:get, "/assets/#{segment['playback']['asset_id']}")["kind"]

    assert_equal source.id, call(:put, "#{path}/effects", { effects: [] })["playback"]["asset_id"]
    call(:put, "#{path}/effects", { effects: [ { type: "gain", params: { db: 100 } } ] }, 422)
    assert_equal "invalid_effects", error_code
    call(:put, "#{path}/effects", {}, 400)
  end

  test "a track's effects are heard on its segments" do
    build_project
    @headers = auth(@user)
    source = generate.asset
    path = "/tracks/#{@track.id}/effects"
    track = call(:put, path, { effects: [ { type: "speed", params: { factor: 2 } } ] })
    assert_equal [ { "type" => "speed", "params" => { "factor" => 2.0 } } ], track["effects"]

    perform_enqueued_jobs
    segment = call(:get, "/projects/#{@project.id}")["tracks"][0].then { |shown| assert_equal(track, shown.except("segments")) && shown["segments"][0] }
    assert_equal [ [], "ready" ], [ segment["effects"], segment["playback"]["status"] ]
    assert_in_delta source.duration_ms / 2, segment["playback"]["duration_ms"], 60
    assert_equal segment, call(:get, "/segments/#{@segment.id}")

    call(:put, path, { effects: [ { type: "fade" } ] }, 422)
    assert_equal "invalid_effects", error_code
    call(:put, path, {}, 400)
  end

  test "a project is exported to a file" do
    build_project
    @headers = auth(@user)
    path = "/projects/#{@project.id}/renders"
    call(:post, path, {}, 422)
    assert_equal "audio_missing", error_code
    generate

    render = call(:post, path, { render: { format: "mp3", gap_ms: 0, loudness_lufs: -16 } }, 202)
    assert_equal [ "queued", 4, { "files" => "mix", "format" => "mp3", "gap_ms" => 0, "loudness_lufs" => -16 } ],
                 render.values_at("status", "revision", "settings")
    perform_enqueued_jobs
    render = call(:get, "/renders/#{render['id']}")
    assert_equal [ "succeeded", true ], render.values_at("status", "has_subtitles")
    assert_equal [ render ], call(:get, path)

    get "/api/v1/assets/#{render['asset_id']}/download", headers: @headers
    get response.location
    assert_equal "audio/mpeg", response.media_type
    assert_includes response.headers["Content-Disposition"], "radio-spot-r4.mp3"

    { "srt" => "application/x-subrip", "vtt" => "text/vtt" }.each do |format, type|
      get "/api/v1/renders/#{render['id']}/subtitles.#{format}", headers: @headers, params: { track_id: @track.id }
      assert_equal [ 200, type, "utf-8" ], [ response.status, response.media_type, response.charset ]
      assert_includes response.body, @segment.text
      assert_includes response.headers["Content-Disposition"], "radio-spot-r4.#{format}"
    end
    call(:get, "/renders/#{render['id']}/subtitles.srt?track_id=#{@project.id}", nil, 422)
    assert_equal "track_not_found", error_code

    zip = call(:post, path, { render: { files: "tracks" } }, 202)
    assert_equal false, zip["has_subtitles"]
    call(:get, "/renders/#{zip['id']}/subtitles.srt", nil, 422)
    assert_equal "subtitles_unavailable", error_code
    call(:post, path, { render: { revision: 99 } }, 404)
    call(:post, path, { render: { format: "ogg" } }, 422)
  end

  test "a file is uploaded and played by a segment" do
    build_project
    @headers = auth(@user)
    path = "/api/v1/workspaces/#{@workspace.id}/assets"
    file = Rack::Test::UploadedFile.new(StringIO.new(generate.asset.blob.download), "text/plain", original_filename: "Rain.wav")
    post path, params: { file:, terms: "Own recording" }, headers: @headers
    assert_response :created
    asset = response.parsed_body["data"]
    assert_equal [ "uploaded_audio", "audio/wav", { "terms" => "Own recording" } ], asset.values_at("kind", "mime_type", "licensing")

    segment = call(:post, "/tracks/#{@track.id}/segments", { segment: { asset_id: asset["id"] } }, 201)
    assert_equal [ "audio", "Rain", "current", asset["id"] ], segment.values_at("kind", "text", "audio_status", "asset_id")
    assert_equal [ "ready", asset["id"], asset["duration_ms"] ], segment["playback"].values_at("status", "asset_id", "duration_ms")
    assert_equal %w[speech audio], call(:get, "/projects/#{@project.id}")["tracks"].first["segments"].pluck("kind")

    post path, params: { file: "text" }, headers: @headers
    assert_equal [ 400, "invalid_request" ], [ response.status, error_code ]
    @workspace.memberships.sole.update!(role: "viewer")
    post path, params: { file: }, headers: @headers
    assert_response :forbidden
  end

  test "the catalogue describes every effect" do
    gain = call(:get, "/effects").find { _1["type"] == "gain" }
    assert_equal %w[segment track], gain["targets"]
    assert_equal({ "default" => 3, "min" => -30, "max" => 20, "step" => 0.5, "unit" => "dB" }, gain["params"]["db"])
  end

  test "pronunciations and voice previews" do
    build_project(text: "Uceda")
    @headers = auth(@user)
    path = "/workspaces/#{@workspace.id}"
    entry = call(:post, "#{path}/pronunciations", { pronunciation: { written: "Uceda", spoken: "oo-SAY-dah" } }, 201)
    call(:post, "#{path}/pronunciations", { pronunciation: { written: "Uceda", spoken: "x" } }, 422)
    call(:patch, "/pronunciations/#{entry['id']}", { pronunciation: { spoken: "oo-THEH-dah" } })
    assert_equal [ [ "Uceda", "oo-THEH-dah" ] ], call(:get, "#{path}/pronunciations").map { _1.values_at("written", "spoken") }
    take = call(:post, "/segments/#{@segment.id}/generations", {}, 202)
    assert_equal [ "Uceda", "oo-THEH-dah" ], take.values_at("text", "spoken_text")
    call(:delete, "/pronunciations/#{entry['id']}", nil, 204)
    assert_empty call(:get, "#{path}/pronunciations")

    body = { voice_preview: { provider: "mock", voice_id: "mock-alto", text: "oo-THEH-dah" } }
    preview = call(:post, "#{path}/voice_previews", body, 202)
    perform_enqueued_jobs
    done = call(:get, "/voice_previews/#{preview['id']}")
    assert_equal [ "succeeded", nil ], done.values_at("status", "error")
    assert_equal done, call(:post, "#{path}/voice_previews", body)
    assert_equal "voice_preview", call(:get, "/assets/#{done['asset_id']}")["kind"]
  end

  test "a script and a line can go anywhere in a track" do
    build_project(text: "One")
    @headers = auth(@user)
    path = "/tracks/#{@track.id}"
    lines = [ { text: "Two", speaker_id: @speaker.id }, { text: "Three" } ]
    added = call(:post, "#{path}/script", { script: { lines: } }, 201)
    assert_equal [ [ "Two", @speaker.id, 2 ], [ "Three", nil, 3 ] ], added.map { _1.values_at("text", "speaker_id", "position") }
    call(:post, "#{path}/script", { script: { position: 1, lines: [ { text: "Zero" } ] } }, 201)
    call(:post, "#{path}/segments", { segment: { text: "And a half", position: 3 } }, 201)
    assert_equal [ [ "Voice", [ "Zero", "One", "And a half", "Two", "Three" ] ] ], outline

    call(:post, "#{path}/script", { script: { lines: [] } }, 422)
    call(:post, "#{path}/script", { script: { lines: [ { text: "Four" }, { text: " " } ] } }, 422)
    call(:post, "#{path}/script", { script: { position: "x", lines: } }, 400)
    call(:post, "#{path}/script", { script: { lines: [ { text: "Four", speaker_id: SecureRandom.uuid } ] } }, 422)
    call(:post, "#{path}/script", { script: { lines: [ { text: "Four" } ] * 501 } }, 422)
    assert_equal 5, outline.dig(0, 1).size
  end

  test "tracks and segments can be moved, and tracks renamed and removed" do
    build_project(text: "One")
    @headers = auth(@user)
    second = call(:post, "/tracks/#{@track.id}/segments", { segment: { text: "Two" } }, 201)
    music = call(:post, "/projects/#{@project.id}/tracks", { track: { name: "Music" } }, 201)

    call(:post, "/segments/#{second['id']}/move", { move: { position: 1 } })
    assert_equal [ [ "Voice", %w[Two One] ], [ "Music", [] ] ], outline
    call(:post, "/segments/#{second['id']}/move", { move: { position: 1, track_id: music["id"] } })
    call(:post, "/tracks/#{music['id']}/move", { move: { position: 1 } })
    call(:patch, "/tracks/#{music['id']}", { track: { name: "Intro" } })
    assert_equal [ "Intro", 12 ], call(:patch, "/tracks/#{music['id']}", { track: { duck_db: 12 } }).values_at("name", "duck_db")
    assert_equal 800, call(:patch, "/segments/#{second['id']}", { segment: { pause_before_ms: 800 } })["pause_before_ms"]
    assert_nil call(:patch, "/segments/#{second['id']}", { segment: { pause_before_ms: nil } })["pause_before_ms"]
    assert_equal [ [ "Intro", %w[Two] ], [ "Voice", %w[One] ] ], outline

    call(:post, "/segments/#{second['id']}/move", { move: { position: "x" } }, 400)
    call(:delete, "/tracks/#{music['id']}", nil, 204)
    assert_equal [ [ "Voice", %w[One] ] ], outline
    call(:get, "/segments/#{second['id']}", nil, 404)
  end

  test "an earlier take can be put back in use" do
    build_project
    @headers = auth(@user)
    first = generate
    generate

    assert_equal first.asset_id, call(:post, "/generations/#{first.id}/select")["asset_id"]
    queued = request_generation
    call(:post, "/generations/#{queued.id}/select", nil, 422)
    assert_equal "generation_not_succeeded", error_code
  end

  test "requests without a valid token are refused" do
    get "/api/v1/workspaces"
    assert_response :unauthorized

    record, plaintext = ApiToken.issue!(user: @user, name: "old")
    record.update!(revoked_at: Time.current)
    get "/api/v1/workspaces", headers: { "Authorization" => "Bearer #{plaintext}" }
    assert_response :unauthorized

    _, expired = ApiToken.issue!(user: @user, name: "expired", expires_at: 1.minute.ago)
    get "/api/v1/workspaces", headers: { "Authorization" => "Bearer #{expired}" }
    assert_response :unauthorized
  end

  test "another workspace's records are indistinguishable from missing ones" do
    build_project
    asset = generate.asset
    render = Renders::Request.call(project: @project.reload, requester: @user).render
    agent = "/agent_sessions/#{Agents::Request.call(project: @project, requester: @user, instruction: 'Hi').id}"
    run = start_workflow([ approval_step ])
    Workflows::Advance.call(run.id)
    workflow, approval = "/workflows/#{run.workflow_id}", "/approvals/#{run.approvals.sole.id}"
    run = "/workflow_runs/#{run.id}"
    membership = "/memberships/#{@workspace.memberships.sole.id}"
    invitation = "/invitations/#{Invitations::Create.call(workspace: @workspace, author: @user, email: 'x@example.com', role: 'viewer').first.id}"
    key = "/api_keys/#{ApiKeys::Create.call(workspace: @workspace, author: @user, name: 'App', role: 'viewer').first.id}"
    webhook = "/webhooks/#{Webhooks::Create.call(workspace: @workspace, author: @user, url: 'http://localhost:1', events: %w[render.failed]).id}"
    pronunciation = "/pronunciations/#{Pronunciations::Save.call(workspace: @workspace, attributes: { written: 'A', spoken: 'B' }).id}"
    preview = VoicePreviews::Request.call(workspace: @workspace, requester: @user, provider: "mock", voice_id: "mock-alto").first
    paths = {
      get: [ "/workspaces/#{@workspace.id}/pronunciations", "/voice_previews/#{preview.id}", webhook, "#{webhook}/deliveries", "/workspaces/#{@workspace.id}/webhooks", "/workspaces/#{@workspace.id}/api_keys", workflow, run, "/projects/#{@project.id}/workflow_runs", "/workspaces/#{@workspace.id}/approvals",
             "/workspaces/#{@workspace.id}/workflows",
             "/workspaces/#{@workspace.id}", "/workspaces/#{@workspace.id}/projects", "/workspaces/#{@workspace.id}/speakers",
             "/workspaces/#{@workspace.id}/memberships", "/workspaces/#{@workspace.id}/invitations", "/workspaces/#{@workspace.id}/usage", "/speakers/#{@speaker.id}", "/projects/#{@project.id}", "/projects/#{@project.id}/revisions",
             "/projects/#{@project.id}/revisions/1", "/segments/#{@segment.id}", "/segments/#{@segment.id}/generations",
             "/generations/#{Generation.last.id}",
             "/projects/#{@project.id}/renders", "/renders/#{render.id}", "/renders/#{render.id}/subtitles.srt", "/assets/#{asset.id}", "/assets/#{asset.id}/download",
             "/projects/#{@project.id}/agent_sessions", agent ],
      post: [ "/workspaces/#{@workspace.id}/pronunciations", "/workspaces/#{@workspace.id}/voice_previews", "/workspaces/#{@workspace.id}/webhooks", "#{webhook}/test", "/workspaces/#{@workspace.id}/api_keys", "/workspaces/#{@workspace.id}/invitations", "/projects/#{@project.id}/workflow_runs", "#{run}/retry", "#{run}/cancel", "#{approval}/approve", "#{approval}/reject",
              "/workspaces/#{@workspace.id}/workflows", "/workspaces/#{@workspace.id}/projects", "/workspaces/#{@workspace.id}/speakers", "/workspaces/#{@workspace.id}/assets",
              "/projects/#{@project.id}/tracks", "/projects/#{@project.id}/revisions/1/restore",
              "/projects/#{@project.id}/renders",
              "/tracks/#{@track.id}/segments", "/tracks/#{@track.id}/script", "/tracks/#{@track.id}/move", "/segments/#{@segment.id}/move",
              "/generations/#{Generation.last.id}/select", "/segments/#{@segment.id}/generations",
              "/projects/#{@project.id}/agent_sessions", "#{agent}/approve", "#{agent}/reject" ],
      patch: [ pronunciation, webhook, workflow, membership, "/projects/#{@project.id}", "/tracks/#{@track.id}", "/segments/#{@segment.id}", "/speakers/#{@speaker.id}/voices/mock" ],
      put: [ "/segments/#{@segment.id}/effects", "/tracks/#{@track.id}/effects" ],
      delete: [ pronunciation, webhook, workflow, membership, invitation, key, "/segments/#{@segment.id}", "/tracks/#{@track.id}" ]
    }

    paths.each { |verb, list| list.each { |path| call(verb, path, {}, 404) } }
  end

  test "a speaker from another workspace cannot be assigned" do
    build_project
    @headers = auth(@user)
    foreign = create_speaker(create_workspace(owner: @user), name: "Elsewhere")

    call(:patch, "/segments/#{@segment.id}", { segment: { speaker_id: foreign.id } }, 422)
    assert_equal "speaker_not_found", error_code
  end

  test "viewers can read but not change anything" do
    build_project
    viewer = create_user("Vera")
    @workspace.memberships.create!(user: viewer, role: "viewer")
    @headers = auth(viewer)

    [ "/projects/#{@project.id}", "/workspaces/#{@workspace.id}" ].each { |path| assert_equal false, call(:get, path)["can_edit"] }
    [ "/workspaces", "/workspaces/#{@workspace.id}/projects" ].each { |path| assert_equal [ false ], call(:get, path).pluck("can_edit") }
    call(:patch, "/segments/#{@segment.id}", { segment: { text: "No" } }, 403)
    call(:post, "/segments/#{@segment.id}/generations", {}, 403)
    call(:post, "/workspaces/#{@workspace.id}/voice_previews", { voice_preview: { provider: "mock", voice_id: "mock-alto" } }, 403)
    call(:post, "/workspaces/#{@workspace.id}/pronunciations", { pronunciation: { written: "A", spoken: "B" } }, 403)
    call(:put, "/segments/#{@segment.id}/effects", { effects: [] }, 403)
    call(:put, "/tracks/#{@track.id}/effects", { effects: [] }, 403)
    call(:post, "/projects/#{@project.id}/renders", {}, 403)
    call(:delete, "/segments/#{@segment.id}", {}, 403)
    call(:post, "/segments/#{@segment.id}/move", { move: { position: 1 } }, 403)
    call(:patch, "/tracks/#{@track.id}", { track: { name: "No" } }, 403)
    call(:post, "/tracks/#{@track.id}/move", { move: { position: 1 } }, 403)
    call(:delete, "/tracks/#{@track.id}", {}, 403)
    call(:post, "/generations/#{request_generation.id}/select", {}, 403)
    call(:post, "/projects/#{@project.id}/revisions/1/restore", {}, 403)
    call(:post, "/projects/#{@project.id}/agent_sessions", { agent_session: { instruction: "Hi" } }, 403)
    agent = Agents::Request.call(project: @project, requester: @user, instruction: "Hi")
    call(:post, "/agent_sessions/#{agent.id}/approve", {}, 403)
    workflow = create_workflow([ export_step ])
    run = start_workflow([ approval_step ])
    Workflows::Advance.call(run.id)
    call(:post, "/projects/#{@project.id}/workflow_runs", { workflow_run: { workflow_id: workflow.id } }, 403)
    call(:post, "/workflow_runs/#{run.id}/cancel", {}, 403)
    call(:post, "/workflow_runs/#{run.id}/retry", {}, 403)
    call(:post, "/approvals/#{run.approvals.sole.id}/approve", {}, 403)
    call(:post, "/approvals/#{run.approvals.sole.id}/reject", {}, 403)
    call(:post, "/workspaces/#{@workspace.id}/workflows", { workflow: { name: "No", steps: [ export_step ] } }, 403)
    call(:patch, "/workflows/#{workflow.id}", { workflow: { name: "No" } }, 403)
    call(:delete, "/workflows/#{workflow.id}", {}, 403)
  end

  test "the agent plans, waits for approval and applies" do
    build_project(text: "One")
    @headers = auth(@user)
    path = "/projects/#{@project.id}/agent_sessions"
    body = { agent_session: { instruction: 'Make this segment say "Two"', focus_segment_id: @segment.id } }
    session = call(:post, path, body, 202)
    assert_equal "planning", session["status"]

    perform_enqueued_jobs
    session = call(:get, "/agent_sessions/#{session['id']}")
    assert_equal "awaiting_approval", session["status"]
    assert_equal({ "from" => "One", "to" => "Two" }, session["changes"]["segments"]["changed"][0]["fields"]["text"])

    applied = call(:post, "/agent_sessions/#{session['id']}/approve")
    assert_equal [ "applied", 4 ], applied.values_at("status", "result_revision_number")
    call(:post, "/agent_sessions/#{session['id']}/reject", {}, 409)
    assert_equal [ applied ], call(:get, path)

    assert_empty call(:get, "/agent_models"), "The rules planner offers no choice"
    call(:post, path, { agent_session: { instruction: "Hi", model: "claude-opus-5-6" } }, 422)
    assert_equal "unknown_model", error_code
    AgentPlanners.current = AgentPlanners::Claude.new(api_key: "test-key", model: "claude-sonnet-5-6")
    assert_equal({ "id" => "claude-sonnet-5-6", "name" => "Claude Sonnet 5.6", "note" => "balanced" },
                 call(:get, "/agent_models").first)
    AgentPlanners.current = AgentPlanners::Rules.new

    foreign = { instruction: "Hi", focus_segment_id: SecureRandom.uuid }
    call(:post, path, { agent_session: foreign }, 422)
    assert_equal "segment_not_found", error_code
  end

  test "bad input gets a structured error" do
    call(:post, "/workspaces", { workspace: { name: " " } }, 422)
    assert_equal "validation_failed", error_code
    call(:post, "/workspaces", {}, 400)
    assert_equal "invalid_request", error_code
    post "/api/v1/workspaces", params: "{oops", headers: @headers.merge("Content-Type" => "application/json")
    assert_response :bad_request
    assert_equal "invalid_request", error_code
  end

  test "providers describe their capabilities" do
    provider = call(:get, "/providers").first

    assert_equal "mock", provider["name"]
    assert_equal [ "text_to_speech" ], provider["models"][0]["operations"]
    assert_equal({ "default" => 1.0, "min" => 0.5, "max" => 2.0 }, provider["models"][0]["options"]["speed"])
  end

  test "usage covers the current month unless dates are given" do
    build_project
    @headers = auth(@user)
    generate
    path = "/workspaces/#{@workspace.id}/usage"
    today = Time.now.utc.to_date

    usage = call(:get, path)
    assert_equal [ today.beginning_of_month.iso8601, today.iso8601 ], usage.values_at("from", "to")
    assert_equal({ "project_id" => @project.id, "project_name" => "Radio spot", "provider" => "mock", "model" => "mock-tts-1",
                   "calls" => 1, "characters" => 21, "cost_micros" => 0, "cost_currency" => "USD" }, usage["rows"].sole)
    assert_empty call(:get, "#{path}?from=2020-01-01&to=2020-01-31")["rows"]
    [ "from=yesterday", "from=2020-02-01&to=2020-01-01" ].each do |query|
      call(:get, "#{path}?#{query}", nil, 400)
      assert_equal "invalid_request", error_code
    end
  end

  test "only the owner sets the monthly spending limit, which everyone sees with the usage" do
    build_project
    path = "/workspaces/#{@workspace.id}"
    editor = create_user("Eve")
    @workspace.memberships.create!(user: editor, role: "editor")
    @headers = auth(@user)
    assert_equal({ "limit_micros" => nil, "spent_micros" => 0, "reserved_micros" => 0 }, call(:get, "#{path}/usage")["this_month"])
    assert_equal 5_000_000, call(:patch, path, { workspace: { monthly_limit_micros: 5_000_000 } })["monthly_limit_micros"]
    [ -1, 1.5, "plenty", 10**15 ].each do |micros|
      call(:patch, path, { workspace: { monthly_limit_micros: micros } }, 422)
      assert_equal "validation_failed", error_code
    end
    call(:patch, path, { workspace: { name: "Other" } }, 400)
    assert_equal "invalid_request", error_code

    @headers = auth(editor)
    assert_equal 5_000_000, call(:get, "#{path}/usage")["this_month"]["limit_micros"]
    call(:patch, path, { workspace: { monthly_limit_micros: nil } }, 403)
    @headers = auth(create_user("Stranger"))
    call(:patch, path, { workspace: { monthly_limit_micros: nil } }, 404)
    @headers = auth(@user)
    assert_nil call(:patch, path, { workspace: { monthly_limit_micros: nil } })["monthly_limit_micros"]
  end

  test "workflows are stored complete and versioned" do
    build_project
    @headers = auth(@user)
    path = "/workspaces/#{@workspace.id}/workflows"
    workflow = call(:post, path, { workflow: { name: "Deliver", steps: [ { operation: "export", params: { format: "mp3" } } ] } }, 201)
    assert_equal({ "operation" => "export", "params" => { "files" => "mix", "format" => "mp3", "gap_ms" => 250, "loudness_lufs" => nil },
                   "condition" => nil, "on_failure" => "stop", "retries" => 0 }, workflow["steps"].sole)

    renamed = call(:patch, "/workflows/#{workflow['id']}", { workflow: { name: "Deliver spot" } })
    assert_equal [ "Deliver spot", 1 ], renamed.values_at("name", "version")
    changed = call(:patch, "/workflows/#{workflow['id']}", { workflow: { steps: [ { operation: "export" } ] } })
    assert_equal [ "wav", 2 ], [ changed["steps"][0]["params"]["format"], changed["version"] ]
    assert_equal [ changed ], call(:get, path)

    call(:post, path, { workflow: { name: "Deliver", steps: [ { operation: "drop" } ] } }, 422)
    assert_equal "invalid_workflow", error_code
    call(:post, path, { workflow: { name: "Deliver" } }, 422)
    call(:post, path, { workflow: { steps: [ { operation: "export" } ] } }, 422)
    assert_equal "validation_failed", error_code
    call(:post, path, { workflow: "Deliver" }, 400)

    call(:delete, "/workflows/#{workflow['id']}", nil, 204)
    assert_empty call(:get, path)
    call(:get, "/workflows/#{workflow['id']}", nil, 404)

    catalogue = call(:get, "/workflow_operations")
    assert_equal %w[apply_effects generate_speech request_approval export], catalogue["operations"].pluck("name")
    assert_includes catalogue["facts"].pluck("name"), "characters_to_generate"
  end

  test "a workflow runs, asks for approval and delivers a file" do
    build_project
    @headers = auth(@user)
    workflow = create_workflow([ { "operation" => "generate_speech" }, export_step(format: "mp3") ])
    path = "/projects/#{@project.id}/workflow_runs"
    run = call(:post, path, { workflow_run: { workflow_id: workflow.id } }, 202)
    assert_equal [ "running", "Deliver", %w[pending pending] ],
                 [ run["status"], run["workflow_name"], run["steps"].pluck("status") ]
    call(:post, path, { workflow_run: { workflow_id: workflow.id } }, 409)
    assert_equal "workflow_active", error_code
    call(:post, path, { workflow_run: { workflow_id: SecureRandom.uuid } }, 422)
    assert_equal "workflow_not_found", error_code

    perform_enqueued_jobs
    run = call(:get, "/workflow_runs/#{run['id']}")
    approval = run["approval"]
    assert_equal [ "awaiting_approval", "cost", { "generations" => 1, "characters" => 21, "cost_micros" => 0 }, [ @segment.id ] ],
                 [ run["status"], *approval.values_at("kind", "estimate", "segment_ids") ]
    assert_equal [ approval ], call(:get, "/workspaces/#{@workspace.id}/approvals?status=pending")

    run = call(:post, "/approvals/#{approval['id']}/approve", { approval: { note: "Go" } })
    assert_equal [ "running", nil ], run.values_at("status", "approval")
    call(:post, "/approvals/#{approval['id']}/reject", {}, 409)
    work_through
    run = call(:get, path).sole
    assert_equal [ "succeeded", 0 ], run.values_at("status", "failed_steps")
    assert_equal "audio/mpeg", call(:get, "/assets/#{run['steps'][1]['output']['asset_id']}")["mime_type"]
    call(:post, "/workflow_runs/#{run['id']}/cancel", {}, 409)
    call(:post, "/workflow_runs/#{run['id']}/retry", {}, 409)
    assert_equal "Go", call(:get, "/workspaces/#{@workspace.id}/approvals").sole["note"]
  end

  private

  def outline
    call(:get, "/projects/#{@project.id}")["tracks"].map { |track| [ track["name"], track["segments"].pluck("text") ] }
  end
end
