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
    @online_payment = StripeClient.enabled?
    @passes = TrainingPass.where(rider: @rider).paid.order(:paid_at).to_a.select { |p| p.season? ? p.valid_until >= Date.current : p.remaining.positive? }
  end
end
