module Admin
  # WLAN-Zugang eines Kontos erzeugen, erneuern, entfernen. Nur Admins, weil das Passwort sichtbar ist.
  class WifiAccessesController < BaseController
    before_action :require_staff
    before_action :set_user

    def show
      response.headers["Cache-Control"] = "no-store"
    end

    def create
      @user.issue_wifi_access!
      redirect_to admin_user_wifi_access_path(@user), notice: t("flash.wifi.issued")
    end

    def destroy
      @user.revoke_wifi_access!
      redirect_to admin_user_wifi_access_path(@user), notice: t("flash.wifi.revoked")
    end

    private
      def set_user = @user = User.find(params[:user_id])
  end
end
