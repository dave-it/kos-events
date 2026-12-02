# Trainingstermine für Fahrer: ansehen, anmelden, abmelden.
class TrainingsController < ApplicationController
  layout "app"
  before_action :require_rider

  def index
    @rider = current_user.rider
    own = TrainingBooking.where(rider_id: @rider.id).pluck(:training_session_id).to_set
    sessions = TrainingSession.visible.upcoming.includes(:bookings).to_a
    # Abgesagte Termine nur zeigen, wenn man selbst angemeldet war.
    @sessions = sessions.reject { |s| s.cancelled? && !own.include?(s.id) }
    @booked_ids = own
  end
end
