require "net/http"

module AudioProviders
  # Google Cloud Text-to-Speech with Chirp 3: HD voices.
  # Voices and limits: https://docs.cloud.google.com/text-to-speech/docs/chirp3-hd
  class Google < Base
    ENDPOINT = "https://texttospeech.googleapis.com/v1/text:synthesize"
    MODEL = "chirp3-hd"
    DEFAULT_LANGUAGES = "en-US,en-GB,es-ES,es-US"
    OPEN_TIMEOUT = 10
    READ_TIMEOUT = 120

    # List price of $30 per million characters. The monthly free allowance is not deducted.
    # https://cloud.google.com/text-to-speech/pricing
    COST_MICROS_PER_CHARACTER = 30

    # Languages Google marks as preview are left out.
    LANGUAGES = %w[
      ar-XA bg-BG bn-IN cmn-CN cs-CZ da-DK de-DE el-GR en-AU en-GB en-IN en-US es-ES es-US et-EE fi-FI fr-CA fr-FR
      gu-IN he-IL hi-IN hr-HR hu-HU id-ID it-IT ja-JP kn-IN ko-KR lt-LT lv-LV ml-IN mr-IN nb-NO nl-BE nl-NL pl-PL
      pt-BR ro-RO ru-RU sk-SK sl-SI sr-RS sv-SE sw-KE ta-IN te-IN th-TH tr-TR uk-UA ur-IN vi-VN
    ].freeze

    # Every voice speaks every language, except those in FEWER_VOICES. Checked against the service's
    # own list of voices on 2026-12-30.
    VOICES = %w[
      Achernar Achird Algenib Algieba Alnilam Aoede Autonoe Callirrhoe Charon Despina Enceladus Erinome Fenrir Gacrux
      Iapetus Kore Laomedeia Leda Orus Puck Pulcherrima Rasalgethi Sadachbia Sadaltager Schedar Sulafat Umbriel
      Vindemiatrix Zephyr Zubenelgenubi
    ].freeze
    FEWER_VOICES = { "ru-RU" => %w[Aoede Charon Fenrir Kore Leda Orus Puck Zephyr] }.freeze

    # languages limits the catalogue to what a studio needs: all of them make over 1,500 voices.
    def initialize(api_key: ENV.fetch("GOOGLE_TTS_API_KEY"),
                   languages: ENV.fetch("GOOGLE_TTS_LANGUAGES", DEFAULT_LANGUAGES).split(",").map(&:strip),
                   endpoint: ENDPOINT)
      unsupported = languages - LANGUAGES
      raise ArgumentError, "Unsupported GOOGLE_TTS_LANGUAGES: #{unsupported.join(', ')}" if unsupported.any?

      @api_key = api_key
      @languages = languages
      @endpoint = URI(endpoint)
    end

    # The documentation allows speeds up to 4.0, but the API reference only up to 2.0.
    def models
      [ ModelSpec.new(id: MODEL, operations: [ :text_to_speech ], max_characters: 5_000, max_bytes: 5_000,
                      options: { "speed" => { default: 1.0, range: 0.25..2.0 } }) ]
    end

    def voices
      @voices ||= @languages.flat_map do |language|
        FEWER_VOICES.fetch(language, VOICES).map { |name| Voice.new(id: "#{language}-Chirp3-HD-#{name}", name:, language:) }
      end
    end

    def max_cost_micros(text:, model:) = text.length * COST_MICROS_PER_CHARACTER

    def generate_speech(text:, voice_id:, model:, options:)
      language = voices.find { _1.id == voice_id }&.language ||
        raise(Error.new("Voice '#{voice_id}' is no longer available.", code: "unknown_voice"))
      response = post(
        input: { text: }, voice: { languageCode: language, name: voice_id },
        audioConfig: { audioEncoding: "LINEAR16", speakingRate: options.fetch("speed") }
      )
      Speech.new(audio: audio_from(response), mime_type: "audio/wav", extension: "wav", request_id: nil,
                 model_version: nil, cost_micros: max_cost_micros(text:, model:), cost_currency: "USD",
                 licensing: { "terms" => "Google Cloud Terms of Service", "url" => "https://cloud.google.com/terms" })
    end

    private

    def post(body)
      request = Net::HTTP::Post.new(@endpoint, "Content-Type" => "application/json", "X-Goog-Api-Key" => @api_key)
      request.body = body.to_json
      proxy = @endpoint.find_proxy
      Net::HTTP.start(@endpoint.host, @endpoint.port, proxy&.host, proxy&.port, proxy&.user, proxy&.password,
                      use_ssl: @endpoint.scheme == "https", open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
        http.request(request)
      end
    rescue Timeout::Error, SystemCallError, SocketError, IOError, OpenSSL::SSL::SSLError, Net::ProtocolError
      raise TransientError, "Google Text-to-Speech could not be reached."
    end

    def audio_from(response)
      refuse_response(response) unless response.is_a?(Net::HTTPSuccess)
      parse(response).fetch("audioContent").unpack1("m0")
    rescue KeyError, ArgumentError, NoMethodError
      raise Error.new("Google Text-to-Speech returned no audio.", code: "invalid_response")
    end

    def refuse_response(response)
      status = response.code.to_i
      raise TransientError.new("Google Text-to-Speech is limiting requests.", code: "rate_limited") if status == 429
      raise TransientError, "Google Text-to-Speech is unavailable (#{status})." if status >= 500

      details = parse(response)["error"].to_h
      reason = Array(details["details"]).filter_map { _1["reason"] if _1.is_a?(Hash) }.first
      # The full message can name the Google Cloud project, so users only get the reason.
      if [ 401, 403 ].include?(status) || reason == "API_KEY_INVALID"
        raise Error.new("Google Text-to-Speech refused AudioOS's credentials (#{reason || status}).", code: "provider_not_authorized")
      end
      raise Error.new("Google Text-to-Speech refused the request: #{details['message'] || status}", code: "provider_rejected")
    end

    def parse(response)
      body = JSON.parse(response.body.to_s)
      body.is_a?(Hash) ? body : {}
    rescue JSON::ParserError
      {}
    end
  end
end
