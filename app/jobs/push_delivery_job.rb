# Schickt eine Push-Nachricht an ein Gerät. Fällt der Push-Dienst kurz aus, wird es noch zweimal versucht.
class PushDeliveryJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError
  retry_on WebPush::TooManyRequests, WebPush::PushServiceError, Net::OpenTimeout, Net::ReadTimeout,
           wait: :polynomially_longer, attempts: 3

  def perform(subscription, payload)
    return unless Push.enabled?

    Push.deliver(subscription, payload)
  rescue WebPush::Unauthorized, WebPush::PayloadTooLarge => e
    Rails.logger.error("Push abgelehnt (#{e.class}): #{e.message.lines.first}")
  end
end
