class TrainingBookingsController < ApplicationController
  before_action :require_rider
  before_action :set_session

  def create
    @session.book!(current_user.rider)
    redirect_to back_path, notice: t("flash.trainings.booked"), status: :see_other
  rescue TrainingSession::NotBookable => e
    redirect_to back_path, alert: t("flash.trainings.#{e.message}"), status: :see_other
  end

  def destroy
    return redirect_to back_path, alert: t("flash.trainings.closed"), status: :see_other unless @session.starts_at.future?

    @session.bookings.where(rider_id: current_user.rider.id).destroy_all
    redirect_to back_path, notice: t("flash.trainings.cancelled_booking"), status: :see_other
  end

  private
    # Aus dem Kalender gebucht: zurück in den Monat des Termins, sonst auf die Trainingsseite.
    def back_path
      params[:from] == "calendar" ? training_calendar_path(month: @session.starts_at.strftime("%Y-%m")) : trainings_path
    end

    def set_session = @session = TrainingSession.visible.find(params[:training_id])
end
