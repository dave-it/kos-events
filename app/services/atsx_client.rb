require "net/http"
require "json"

# Schnittstelle zu data.atsx.org: Anmelden mit Benutzername und Passwort liefert ein Token,
# damit werden die Anmeldungen eines Events abgerufen.
class AtsxClient
  class Error < StandardError; end
  class AuthenticationFailed < Error; end
  class NotFound < Error; end
  class Unreachable < Error; end

  BASE_URL = "https://data.atsx.org/api".freeze
  NETWORK_ERRORS = [ SocketError, Timeout::Error, EOFError, Errno::ECONNREFUSED, Errno::ECONNRESET, Errno::EHOSTUNREACH, OpenSSL::SSL::SSLError ].freeze

  # Die Adresse lässt sich nur im Test über config.x.atsx_base_url ersetzen.
  def initialize(username:, password:, base_url: Rails.configuration.x.atsx_base_url || BASE_URL)
    @username = username
    @password = password
    @base_url = base_url
  end

  # Anmeldungen eines Events: eine Liste von Hashes (Schlüssel wie bei ATSX, z. B. "firstname", "category", "bib").
  def registrations(event_id)
    body = request(Net::HTTP::Get, "/events/#{Integer(event_id)}/registrations", token: token)
    entries = body.is_a?(Hash) ? body["entries"] : nil
    raise Error, "Unerwartete Antwort von ATSX" unless entries.is_a?(Array)

    entries
  end

  private
    def token
      @token ||= begin
        body = request(Net::HTTP::Post, "/authenticate", payload: { username: @username, password: @password })
        body.is_a?(Hash) && body["token"].presence or raise AuthenticationFailed, "ATSX hat kein Token geliefert"
      end
    end

    def request(klass, path, token: nil, payload: nil)
      uri = URI.parse("#{@base_url}#{path}")
      req = klass.new(uri)
      req["Accept"] = "application/json"
      req["Authorization"] = "Bearer #{token}" if token
      if payload
        req["Content-Type"] = "application/json"
        req.body = payload.to_json
      end

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 10, read_timeout: 30) { |http| http.request(req) }
      handle(response)
    rescue *NETWORK_ERRORS => e
      raise Unreachable, "ATSX nicht erreichbar (#{e.class})"
    end

    def handle(response)
      case response.code.to_i
      when 200..299 then JSON.parse(response.body.to_s)
      when 400, 401, 403 then raise AuthenticationFailed, "ATSX hat die Anmeldung abgelehnt (HTTP #{response.code})"
      when 404 then raise NotFound, "ATSX kennt dieses Event nicht"
      else raise Error, "ATSX antwortete mit HTTP #{response.code}"
      end
    rescue JSON::ParserError
      raise Error, "Unerwartete Antwort von ATSX"
    end
end
