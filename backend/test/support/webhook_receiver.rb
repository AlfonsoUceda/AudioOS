require "socket"

# Another application on this computer. Answers each request with the next status, repeating the last.
# certificate: [ certificate, key ] to answer over HTTPS.
class WebhookReceiver
  Message = Data.define(:path, :headers, :body) do
    def json = JSON.parse(body)
  end

  attr_reader :url, :messages

  def initialize(*statuses, certificate: nil)
    @statuses = statuses
    @messages = []
    @server = TCPServer.new("127.0.0.1", 0)
    @url = "#{certificate ? 'https' : 'http'}://127.0.0.1:#{@server.addr[1]}/hooks?from=audioos"
    @server = secure(@server, *certificate) if certificate
    @thread = Thread.new { loop { serve_next } }
    @thread.report_on_exception = false
  end

  def close
    @thread.kill
    @server.close
  end

  private

  def secure(server, certificate, key)
    context = OpenSSL::SSL::SSLContext.new
    context.add_certificate(certificate, key)
    OpenSSL::SSL::SSLServer.new(server, context)
  end

  def serve_next
    serve(@server.accept)
  rescue OpenSSL::SSL::SSLError
    # The caller did not trust the certificate.
  end

  def serve(client)
    path = client.gets.split[1]
    headers = {}
    while (line = client.gets.strip) != ""
      name, value = line.split(": ", 2)
      headers[name.downcase] = value
    end
    @messages << Message.new(path:, headers:, body: client.read(headers["content-length"].to_i))
    status = @statuses.size > 1 ? @statuses.shift : @statuses.first
    sleep if status == :silent
    client.write("HTTP/1.1 #{status} Status\r\nLocation: http://127.0.0.1:1/\r\nContent-Length: 1000000\r\n\r\nonly the start")
    client.close
  end
end
