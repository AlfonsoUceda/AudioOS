require "socket"

# A local HTTP server that answers every request with the same response, so tests exercise the real
# client library without reaching the paid API.
class FakeClaudeApi
  attr_reader :requests, :url

  def self.open(**options)
    api = new(**options)
    yield api
  ensure
    api&.close
  end

  def initialize(content: [], stop_reason: "end_turn", status: 200, model: "test-model", usage: { input_tokens: 1, output_tokens: 1 })
    @status = status
    @body = { id: "msg_1", type: "message", role: "assistant", model:, content:, stop_reason:,
              stop_sequence: nil, usage: }.to_json
    @requests = []
    @server = TCPServer.new("127.0.0.1", 0)
    @url = "http://127.0.0.1:#{@server.addr[1]}"
    @thread = Thread.new { loop { answer(@server.accept) } }
  end

  def close
    @thread.kill
    @server.close
  end

  private

  def answer(socket)
    socket.gets
    headers = {}
    while (line = socket.gets.chomp).present?
      name, value = line.split(": ", 2)
      headers[name.downcase] = value
    end
    @requests << { headers:, body: JSON.parse(socket.read(headers["content-length"].to_i)) }
    socket.write("HTTP/1.1 #{@status} Status\r\nContent-Type: application/json\r\n" \
                 "Content-Length: #{@body.bytesize}\r\nConnection: close\r\n\r\n#{@body}")
  ensure
    socket.close
  end
end
