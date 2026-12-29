class TrainingBookingsController < ApplicationController
  before_action :require_rider
  before_action :set_session

  def create
    @session.book!(acting_rider, paid: StripeClient.enabled?)
    redirect_to back_path, notice: t("flash.trainings.booked"), status: :see_other
  rescue TrainingSession::NotBookable => e
    return redirect_to new_training_pass_path(training_id: @session.id, for: for_rider(acting_rider)), status: :see_other if e.message == "unpaid"

    redirect_to back_path, alert: t("flash.trainings.#{e.message}"), status: :see_other
  end

  def destroy
    return redirect_to back_path, alert: t("flash.trainings.closed"), status: :see_other unless @session.starts_at.future?

    booking = @session.bookings.find_by(rider_id: acting_rider.id)
    if booking&.training_pass && !@session.cancelled? && @session.starts_at < TrainingPass::CANCEL_DEADLINE.from_now
      return redirect_to back_path, alert: t("flash.trainings.too_late"), status: :see_other
    end

    booking&.destroy
    redirect_to back_path, notice: t("flash.trainings.cancelled_booking"), status: :see_other
  end

  private
    # Aus dem Kalender gebucht: zurück in den Monat des Termins, sonst auf die Trainingsseite.
    def back_path
      params[:from] == "calendar" ? training_calendar_path(month: @session.starts_at.strftime("%Y-%m")) : trainings_path
    end

    def set_session = @session = TrainingSession.visible.find(params[:training_id])
end
