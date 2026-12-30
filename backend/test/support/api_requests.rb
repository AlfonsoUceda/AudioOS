# Calls the API as the user whose headers are in @headers.
module ApiRequests
  def auth(user) = { "Authorization" => "Bearer #{ApiToken.issue!(user:, name: 'test').last}" }

  def call(verb, path, body = nil, status = 200, extra_headers = {})
    process(verb, "/api/v1#{path}", params: body, headers: @headers.merge(extra_headers), as: (:json unless verb == :get))
    assert_response status, "#{verb} #{path}: #{response.body}"
    response.parsed_body["data"] if response.body.present?
  end

  def error_code = response.parsed_body.dig("error", "code")
end
