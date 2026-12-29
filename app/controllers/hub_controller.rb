# Fahrerlager: persönlicher Bereich für eingeladene Fahrer.
class HubController < ApplicationController
  layout "app"
  before_action :require_rider
  before_action :set_rider

  def show
    @registrations = @rider.registrations.includes(:event, :category).joins(:event).order("events.starts_at DESC").to_a
    @next_event = Event.published.upcoming.first
    @my_trainings = TrainingSession.visible.upcoming.joins(:bookings).where(training_bookings: { rider_id: @rider.id }).limit(3).to_a
    @next_registrations = @registrations.select { |r| r.event_id == @next_event&.id }
    @waiver_state = WaiverStatus.for(@rider, @next_event, registrations: @next_registrations) if @next_registrations.any?
    @announcements = ChatMessage.joins(:chat_room).merge(ChatRoom.readable_by(current_user).where(organizers_only: true))
                                .includes(:chat_room, user: :rider).order(id: :desc).limit(3)
  end

  def profile
    # Waiver für kommende Events, bei denen der Fahrer angemeldet ist.
    @waiver_events = Event.published.where(id: @rider.registrations.select(:event_id))
                          .where("COALESCE(ends_at, starts_at) >= ?", Time.current.beginning_of_day).order(:starts_at).to_a
    @waiver_states = @waiver_events.to_h { |event| [ event.id, WaiverStatus.for(@rider, event) ] }
  end

  def edit
  end

  def update
    if @rider.update(profile_params)
      remember_locale(@rider.locale)
      redirect_to profile_hub_path(for: for_rider(@rider)), notice: t("flash.hub.saved", locale: @rider.locale)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def set_rider = @rider = acting_rider

    def profile_params
      params.expect(rider: %i[firstname lastname nickname nation birthday organization info public_profile locale])
    end
end
