require "socket"

# Answers one HTTP request with a fixed response, so adapters are tested over a real connection.
class StubServer
  attr_reader :url, :request_line, :headers, :body

  def initialize(status, body)
    @server = TCPServer.new("127.0.0.1", 0)
    @url = "http://127.0.0.1:#{@server.addr[1]}/v1/text:synthesize"
    @thread = Thread.new { serve(status, body) }
  end

  def close
    @server.close
    @thread.kill
  end

  private

  def serve(status, response)
    client = @server.accept
    @request_line = client.gets.strip
    @headers = {}
    while (line = client.gets.strip) != ""
      name, value = line.split(": ", 2)
      @headers[name.downcase] = value
    end
    @body = client.read(@headers["content-length"].to_i)
    client.write("HTTP/1.1 #{status} Status\r\nContent-Length: #{response.bytesize}\r\nConnection: close\r\n\r\n#{response}")
    client.close
  end
end
