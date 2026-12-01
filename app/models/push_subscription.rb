# Ein Gerät (Browser oder installierte App), das Push-Benachrichtigungen erhalten will.
# Endpoint und Schlüssel stammen vom Push-Dienst des Browsers; sie werden beim Abschalten gelöscht.
class PushSubscription < ApplicationRecord
  belongs_to :user

  validates :endpoint, presence: true, uniqueness: true, length: { maximum: 2048 }
  validates :p256dh, :auth, presence: true
  validate :endpoint_is_https

  before_validation { self.user_agent = user_agent&.truncate(255) }

  private
    def endpoint_is_https
      uri = URI.parse(endpoint.to_s)
      errors.add(:endpoint, :invalid) unless uri.is_a?(URI::HTTPS) && uri.host.present?
    rescue URI::InvalidURIError
      errors.add(:endpoint, :invalid)
    end
end
