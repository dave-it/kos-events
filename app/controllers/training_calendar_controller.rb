# Öffentlicher Trainingskalender (Monatsansicht). Anmelden zu Terminen geht mit Fahrerprofil.
class TrainingCalendarController < ApplicationController
  allow_unauthenticated_access only: :show
  before_action :resume_session
  layout :public_or_app_layout

  def show
    @month = parse_month(params[:month])
    range = @month.beginning_of_week..@month.end_of_month.end_of_week
    @days = range.to_a
    sessions = TrainingSession.where(starts_at: range.first.beginning_of_day..range.last.end_of_day)
                              .includes(:bookings).order(:starts_at).to_a
    # Verborgene Termine sehen nur die, die sie ändern dürfen.
    sessions.select! { |s| s.published? || current_user&.can_edit_training?(s) }
    @sessions_by_day = sessions.group_by { |s| s.starts_at.to_date }
    @rider = current_user&.rider if current_user && (current_user.rider_role? || current_user.staff_role?)
    @booked_ids = @rider ? TrainingBooking.where(rider_id: @rider.id).pluck(:training_session_id).to_set : Set.new
  end

  # Ziel für "Anmelden": nach der Anmeldung zurück in den Kalender.
  def sign_in
    redirect_to training_calendar_path(month: params[:month].presence)
  end

  private
    def parse_month(value)
      month = Date.strptime(value.to_s, "%Y-%m")
      month.year.between?(2020, 2100) ? month : Date.current.beginning_of_month
    rescue Date::Error
      Date.current.beginning_of_month
    end
end
