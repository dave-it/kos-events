# Benachrichtigt Mitglieder über eine neue Chat-Nachricht, so wie sie es eingestellt haben:
# Push aufs Gerät, E-Mail oder beides. Ankündigungen (nur Organisatoren schreiben) und Chat
# (alle übrigen Kanäle) lassen sich getrennt einstellen.
class ChatNotificationJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError

  ACTIVE_READER = 10.minutes # wer gerade im Chat liest, braucht keine Mail
  EMAIL_INTERVAL = 30.minutes # höchstens eine Mail je Kanal in diesem Abstand (Ankündigungen: jede)

  def perform(message)
    room = message.chat_room
    category = room.organizers_only? ? :announcements : :chat

    recipients(room, message).each do |user|
      push(user, room, message) if user.wants?(category, :push)
      email(user, room, message, category) if user.wants?(category, :email)
    end
  end

  private
    # Wer den Kanal lesen darf und die App nutzen kann, ohne den Absender.
    def recipients(room, message)
      User.where(role: room.audience + %w[staff subadmin]).where.not(id: message.user_id)
          .includes(:rider, :push_subscriptions)
          .select { |user| user.app_user? && user.login_allowed? && room.readable_by?(user) }
    end

    def push(user, room, message)
      return unless Push.enabled? && user.push_subscriptions.any?

      payload = I18n.with_locale(user.notification_locale) do
        { title: room.name, body: "#{message.author_name}: #{message.body.truncate(140)}",
          tag: "room-#{room.id}", url: Rails.application.routes.url_helpers.chat_room_path(room) }
      end
      user.push_subscriptions.each { |subscription| PushDeliveryJob.perform_later(subscription, payload) }
    end

    def email(user, room, message, category)
      read = ChatRead.find_or_create_by!(chat_room: room, user: user)
      return if read.updated_at > ACTIVE_READER.ago && read.last_read_message_id.positive?
      return if category == :chat && read.emailed_at && read.emailed_at > EMAIL_INTERVAL.ago

      read.update_columns(emailed_at: Time.current)
      NotificationMailer.chat_message(user, message).deliver_later
    end
end
