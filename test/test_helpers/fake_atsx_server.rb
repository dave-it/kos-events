require "socket"
require "json"

# Kleiner Nachbau von data.atsx.org für Tests: Anmeldung (POST /api/authenticate) und
# Anmeldungen eines Events (GET /api/events/:id/registrations).
class FakeAtsxServer
  TOKEN = "fake-token".freeze

  attr_reader :requests

  def initialize(username:, password:, events: {})
    @username = username
    @password = password
    @events = events
    @requests = []
    @server = TCPServer.new("127.0.0.1", 0)
    @thread = Thread.new { serve }
  end

  def base_url = "http://127.0.0.1:#{@server.addr[1]}/api"

  def stop
    @server.close
    @thread.kill
  end

  private
    def serve
      loop do
        client = @server.accept
        Thread.new(client) { |c| handle(c) }
      end
    rescue IOError, Errno::EBADF
      nil
    end

    def handle(client)
      request_line = client.gets or return
      method, path, = request_line.split
      headers = {}
      while (line = client.gets) && line != "\r\n"
        key, value = line.split(":", 2)
        headers[key.downcase] = value.to_s.strip
      end
      body = client.read(headers["content-length"].to_i).to_s
      @requests << { method: method, path: path, authorization: headers["authorization"] }

      status, payload = route(method, path, headers, body)
      json = payload.is_a?(String) ? payload : payload.to_json
      client.write "HTTP/1.1 #{status} X\r\nContent-Type: application/json\r\nContent-Length: #{json.bytesize}\r\nConnection: close\r\n\r\n#{json}"
    ensure
      client&.close
    end

    def route(method, path, headers, body)
      if method == "POST" && path == "/api/authenticate"
        credentials = JSON.parse(body)
        return [ 401, { message: "bad credentials" } ] unless credentials["username"] == @username && credentials["password"] == @password

        [ 200, { token: TOKEN } ]
      elsif method == "GET" && (m = path.match(%r{\A/api/events/(\d+)/registrations\z}))
        return [ 401, { message: "unauthorized" } ] unless headers["authorization"] == "Bearer #{TOKEN}"

        entries = @events[m[1].to_i]
        entries.is_a?(String) ? [ 200, entries ] : (entries ? [ 200, { entries: entries } ] : [ 404, { message: "no such event" } ])
      else
        [ 404, { message: "not found" } ]
      end
    end
end
