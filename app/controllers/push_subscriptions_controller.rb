# Gerät für Push-Benachrichtigungen an- und abmelden (vom Schalter in den Benachrichtigungs-Einstellungen).
class PushSubscriptionsController < ApplicationController
  before_action :require_app_user
  rate_limit to: 30, within: 1.minute, by: -> { Current.user.id }, with: -> { head :too_many_requests }

  def create
    return head :service_unavailable unless Push.enabled?

    subscription = PushSubscription.find_or_initialize_by(endpoint: params.require(:endpoint))
    # Ein Gerät gehört dem zuletzt angemeldeten Konto (gemeinsam genutzte Geräte).
    subscription.assign_attributes(user: current_user, user_agent: request.user_agent,
                                   p256dh: params.dig(:keys, :p256dh), auth: params.dig(:keys, :auth))
    if subscription.save
      head :no_content
    else
      head :unprocessable_entity
    end
  end

  # Schickt eine Test-Nachricht an die Geräte des Kontos.
  def test
    return head :service_unavailable unless Push.enabled? && current_user.push_subscriptions.any?

    payload = I18n.with_locale(current_user.notification_locale) do
      { title: t("app.title"), body: t("notification_settings.show.test_body"), tag: "test", url: notification_settings_path }
    end
    current_user.push_subscriptions.each { |subscription| PushDeliveryJob.perform_later(subscription, payload) }
    head :no_content
  end

  def destroy
    current_user.push_subscriptions.where(endpoint: params.require(:endpoint)).destroy_all
    head :no_content
  end
end
