# Bereich für Besucher und Helfer. Besucher sehen einen Überblick über Events und Ergebnisse,
# Helfer haben zusätzlich Ankündigungen und ihre Chat-Kanäle (App-Oberfläche).
class GuestController < ApplicationController
  layout :layout_for_role
  before_action :require_guest

  def show
    @upcoming = Event.published.where("starts_at >= ?", Time.current.beginning_of_day).order(:starts_at)
    @recent = Event.published.where("starts_at < ?", Time.current.beginning_of_day).order(starts_at: :desc).limit(5)
    return unless current_user.helper_role?

    # Eigene Einsätze: über den Kontakt, der mit dem Konto verknüpft ist, für kommende Events.
    @assignments = current_user.helper_contact ? current_user.helper_contact.assignments.joins(:event)
                                                       .where("events.starts_at >= ?", Time.current.beginning_of_day - 1.day)
                                                       .includes(:event, helper_position: :area).order(:meeting_at).to_a : []
    @rooms = ChatRoom.readable_by(current_user).ordered.to_a
    @unread = ChatRoom.unread_counts(current_user, @rooms)
    @announcements = ChatMessage.joins(:chat_room).merge(ChatRoom.readable_by(current_user).where(organizers_only: true))
                                .includes(:chat_room, user: :rider).order(id: :desc).limit(3)
    render :helper
  end

  private
    def layout_for_role = current_user.helper_role? ? "app" : "auth"
end
