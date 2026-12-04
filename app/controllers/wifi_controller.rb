# Eigener Zugang zum Athleten-WLAN mit Anleitung. Zu sehen nur für das angemeldete Konto selbst.
class WifiController < ApplicationController
  def show
    return head :not_found unless current_user.wifi?

    response.headers["Cache-Control"] = "no-store"
    render layout: public_or_app_layout
  end
end
