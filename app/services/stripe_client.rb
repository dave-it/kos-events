require "net/http"
require "json"

# Stripe Checkout ohne zusätzliches Gem. Ohne STRIPE_SECRET_KEY und STRIPE_WEBHOOK_SECRET ist die
# Online-Zahlung aus, und Trainings werden wie bisher ohne Zahlung gebucht.
class StripeClient
  class Error < StandardError; end

  BASE_URL = "https://api.stripe.com/v1".freeze
  TOLERANCE = 5.minutes

  def self.secret_key = ENV["STRIPE_SECRET_KEY"].presence
  def self.webhook_secret = ENV["STRIPE_WEBHOOK_SECRET"].presence
  def self.enabled? = secret_key.present? && webhook_secret.present?

  def create_checkout_session(params) = request(Net::HTTP::Post, "/checkout/sessions", params)
  def checkout_session(id) = request(Net::HTTP::Get, "/checkout/sessions/#{ERB::Util.url_encode(id)}")

  # Prüft die Kopfzeile "Stripe-Signature" eines Webhooks.
  def self.valid_signature?(payload, header, secret: webhook_secret, now: Time.current)
    parts = header.to_s.split(",").map { |part| part.split("=", 2) }
    timestamp = parts.assoc("t")&.last.to_i
    return false if secret.blank? || (now.to_i - timestamp).abs > TOLERANCE

    expected = OpenSSL::HMAC.hexdigest("SHA256", secret, "#{timestamp}.#{payload}")
    parts.any? { |key, value| key == "v1" && ActiveSupport::SecurityUtils.secure_compare(expected, value.to_s) }
  end

  private
    def request(klass, path, params = nil)
      uri = URI.parse("#{BASE_URL}#{path}")
      req = klass.new(uri)
      req.basic_auth(self.class.secret_key, "")
      req.set_form_data(params) if params
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 15) { |http| http.request(req) }
      raise Error, "Stripe antwortet mit #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body)
    rescue SocketError, Timeout::Error, SystemCallError, OpenSSL::SSL::SSLError, EOFError, JSON::ParserError => e
      raise Error, "Stripe nicht erreichbar (#{e.class})"
    end
end
