class ChatMessage < ApplicationRecord
  MAX_LENGTH = 2000

  belongs_to :chat_room
  belongs_to :user, optional: true

  normalizes :body, with: ->(b) { b.gsub("\r\n", "\n").strip }

  validates :body, presence: true, length: { maximum: MAX_LENGTH }

  after_create_commit -> { broadcast_append_to chat_room, target: "chat_messages" }
  after_create_commit -> { ChatNotificationJob.perform_later(self) }
  after_destroy_commit -> { broadcast_remove_to chat_room }

  def author_name = user&.display_name || "–"

  def deletable_by?(other) = other.present? && (other.chat_organizer? || user_id == other.id || chat_room.led_by?(other))
end
