require "net/http"

module Webhooks
  # Sends one HTTP request to an address that a customer chose, without letting them reach anything
  # inside our own network. The name is resolved here and the connection goes to the address that was
  # checked, so the name cannot point elsewhere a moment later. Redirects are not followed.
  class Post
    class Failed < StandardError; end

    TIME_LIMIT = 10
    PUBLIC_IPV6 = IPAddr.new("2000::/3")
    NOT_PUBLIC = %w[
      0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.0.0.0/24 192.0.2.0/24
      192.88.99.0/24 192.168.0.0/16 198.18.0.0/15 198.51.100.0/24 203.0.113.0/24 224.0.0.0/4 240.0.0.0/4
      2001::/23 2001:db8::/32 2002::/16 3fff::/20
    ].map { IPAddr.new(_1) }.freeze

    # Returns the status of the answer. Raises Failed when there is none.
    def self.call(...) = new(...).call

    def self.public?(address)
      ip = IPAddr.new(address)
      (ip.ipv4? || PUBLIC_IPV6.include?(ip)) && NOT_PUBLIC.none? { _1.family == ip.family && _1.include?(ip) }
    end

    def initialize(url:, headers:, body:)
      @uri = URI.parse(url)
      @headers = headers
      @body = body
    end

    def call
      Timeout.timeout(TIME_LIMIT) { post(checked_address) }
    rescue Timeout::Error
      raise Failed, "No answer within #{TIME_LIMIT} seconds."
    rescue SocketError
      raise Failed, "The address does not exist."
    rescue OpenSSL::SSL::SSLError
      raise Failed, "The secure connection failed. Check the certificate."
    rescue SystemCallError, IOError, Net::ProtocolError, Net::HTTPBadResponse
      raise Failed, "Could not connect."
    end

    private

    attr_reader :uri, :headers, :body

    # One address that is not public is reason enough to refuse the name.
    def checked_address
      addresses = Addrinfo.getaddrinfo(uri.hostname, uri.port, nil, :STREAM).map(&:ip_address)
      unless Rails.configuration.x.webhooks.allow_private || addresses.all? { self.class.public?(_1) }
        raise Failed, "The address is not on the public internet."
      end

      addresses.find { IPAddr.new(_1).ipv4? } || addresses.first # IPv6 is not available everywhere we may run.
    end

    def post(address)
      http = Net::HTTP.new(uri.hostname, uri.port, nil) # Never through a proxy, which would resolve the name again.
      http.ipaddr = address
      http.use_ssl = uri.scheme == "https"
      http.max_retries = 0
      request = Net::HTTP::Post.new(uri.request_uri, headers)
      request.body = body
      # Leaves without reading the answer's body, which could be endless.
      catch(:status) { http.start { http.request(request) { |response| throw :status, response.code.to_i } } }
    end
  end
end
