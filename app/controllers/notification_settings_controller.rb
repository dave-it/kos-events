# Welche Mitteilungen per Push, E-Mail oder beides kommen, und Push auf diesem Gerät.
class NotificationSettingsController < ApplicationController
  layout "app"
  before_action :require_app_user

  def show
  end

  def update
    current_user.update!(settings_params)
    redirect_to notification_settings_path, notice: t("flash.notifications.saved")
  end

  private
    def settings_params
      keys = User::NOTIFICATION_CATEGORIES.product(User::NOTIFICATION_CHANNELS).map { |category, channel| :"notify_#{category}_#{channel}" }
      params.expect(user: keys)
    end
end
