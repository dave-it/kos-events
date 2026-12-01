# Versand von Web-Push-Nachrichten (VAPID). Ohne Schlüssel in der Umgebung bleibt Push aus.
# Schlüssel erzeugen: bin/rails push:keys (siehe docs/deployment.md).
module Push
  module_function

  def public_key = ENV["VAPID_PUBLIC_KEY"].presence
  def private_key = ENV["VAPID_PRIVATE_KEY"].presence
  def enabled? = public_key.present? && private_key.present?
  def subject = ENV["VAPID_SUBJECT"].presence || "mailto:#{ENV.fetch("MAIL_FROM", "no-reply@ice-cross.at")}"

  # Schickt +payload+ (Hash: title, body, url, tag) verschlüsselt an ein Gerät.
  # Abgelaufene oder widerrufene Geräte werden gelöscht, alles andere meldet der Aufrufer weiter.
  def deliver(subscription, payload)
    WebPush.payload_send(
      message: payload.to_json,
      endpoint: subscription.endpoint, p256dh: subscription.p256dh, auth: subscription.auth,
      vapid: { subject: subject, public_key: public_key, private_key: private_key },
      ttl: 6.hours.to_i, urgency: "normal"
    )
    subscription.update_columns(last_sent_at: Time.current)
    :sent
  rescue WebPush::ExpiredSubscription, WebPush::InvalidSubscription
    subscription.destroy
    :gone
  end
end
