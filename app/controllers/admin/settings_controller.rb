module Admin
  # Persönliche Einstellungen des Team-Kontos: derzeit der ATSX-Zugang.
  class SettingsController < BaseController
    def show
    end

    def update
      user = current_user
      if params[:remove_atsx].present?
        user.update!(atsx_username: nil, atsx_password: nil)
        redirect_to admin_settings_path, notice: t("flash.settings.atsx_removed")
      else
        attributes = params.expect(user: %i[atsx_username atsx_password])
        # Ein leeres Passwortfeld lässt das gespeicherte Passwort unverändert.
        attributes.delete(:atsx_password) if attributes[:atsx_password].blank?
        user.update!(attributes)
        redirect_to admin_settings_path, notice: t("flash.settings.atsx_saved")
      end
    end
  end
end
