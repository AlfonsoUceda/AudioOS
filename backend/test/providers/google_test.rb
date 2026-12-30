require "test_helper"

class GoogleProviderTest < ActiveSupport::TestCase
  VOICE = "es-ES-Chirp3-HD-Kore"

  test "sends the request Google documents and returns its audio with the list price" do
    speech = request = nil
    respond(200, { audioContent: [ "RIFF audio" ].pack("m0") }.to_json) do |google, server|
      speech = speak(google, text: "¡Adiós!", speed: 1.5)
      request = server
    end

    assert_equal "POST /v1/text:synthesize HTTP/1.1", request.request_line
    assert_equal [ "secret", "application/json" ], request.headers.values_at("x-goog-api-key", "content-type")
    assert_equal({ "input" => { "text" => "¡Adiós!" }, "voice" => { "languageCode" => "es-ES", "name" => VOICE },
                   "audioConfig" => { "audioEncoding" => "LINEAR16", "speakingRate" => 1.5 } }, JSON.parse(request.body))
    assert_equal [ "RIFF audio", "audio/wav", 210, "USD" ],
                 [ speech.audio, speech.mime_type, speech.cost_micros, speech.cost_currency ]
  end

  test "outages and rate limits can be retried" do
    assert_failure(AudioProviders::TransientError, "rate_limited", 429)
    assert_failure(AudioProviders::TransientError, "provider_unavailable", 503, "<html>")

    server = StubServer.new(200, "")
    server.close
    error = assert_raises(AudioProviders::TransientError) { speak(google(server)) }
    assert_equal "provider_unavailable", error.code
  end

  test "refusals are not retried, and do not reveal the account" do
    body = { error: { message: "Project 123 is wrong.", details: [ { reason: "API_KEY_INVALID" } ] } }.to_json
    error = assert_failure(AudioProviders::Error, "provider_not_authorized", 400, body)
    assert_equal "Google Text-to-Speech refused AudioOS's credentials (API_KEY_INVALID).", error.message
    assert_failure(AudioProviders::Error, "provider_not_authorized", 403)

    error = assert_failure(AudioProviders::Error, "provider_rejected", 400, { error: { message: "Too long." } }.to_json)
    assert_equal "Google Text-to-Speech refused the request: Too long.", error.message
  end

  test "a response without audio is an error" do
    [ "{}", "[]", "nonsense", { audioContent: "***" }.to_json ].each do |body|
      assert_failure(AudioProviders::Error, "invalid_response", 200, body)
    end
  end

  test "offers every voice in the chosen languages only" do
    google = AudioProviders::Google.new(api_key: "secret", languages: %w[es-ES ja-JP ru-RU])

    assert_equal 68, google.voices.size
    assert_not google.voice?("ru-RU-Chirp3-HD-Achird")
    assert google.voice?("ja-JP-Chirp3-HD-Puck")
    assert_not google.voice?("en-US-Chirp3-HD-Puck")
    assert_raises(ArgumentError) { AudioProviders::Google.new(api_key: "secret", languages: %w[xx-XX]) }
  end

  test "limits the text by its size in bytes" do
    google = AudioProviders::Google.new(api_key: "secret", languages: %w[ja-JP])
    validate = ->(text) { google.validate_speech_request!(text:, model: "chirp3-hd", voice_id: "ja-JP-Chirp3-HD-Puck", options: {}) }

    assert_equal({ "speed" => 1.0 }, validate.call("あ" * 1_666))
    assert_equal "text_too_long", assert_raises(DomainError) { validate.call("あ" * 1_667) }.code
  end

  private

  def google(server) = AudioProviders::Google.new(api_key: "secret", languages: %w[es-ES], endpoint: server.url)

  def speak(google, text: "Hola", speed: 1.0)
    google.generate_speech(text:, voice_id: VOICE, model: "chirp3-hd", options: { "speed" => speed })
  end

  def respond(status, body)
    server = StubServer.new(status, body)
    yield google(server), server
  ensure
    server&.close
  end

  def assert_failure(type, code, status, body = "{}")
    respond(status, body) do |google|
      error = assert_raises(AudioProviders::Error) { speak(google) }
      assert_equal [ type, code ], [ error.class, error.code ]
      error
    end
  end
end
