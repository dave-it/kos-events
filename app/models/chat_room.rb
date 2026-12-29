# Chat-Kanal zur Koordination. Wer ihn sieht, steht in +audience+; Organisatoren (staff)
# sehen und beschreiben jeden Kanal. Bei +organizers_only+ liest die Zielgruppe nur mit.
# Bei +restricted+ (Untergruppe, z. B. Videoteam) sehen ihn von der Zielgruppe nur die Mitglieder.
class ChatRoom < ApplicationRecord
  AUDIENCES = %w[rider helper visitor].freeze

  has_many :messages, class_name: "ChatMessage", dependent: :delete_all
  has_many :reads, class_name: "ChatRead", dependent: :delete_all
  has_many :memberships, class_name: "ChatMembership", dependent: :delete_all
  has_many :members, through: :memberships, source: :user

  normalizes :audience, with: ->(roles) { Array(roles).compact_blank.uniq }
  normalizes :contact_category, with: ->(value) { value.to_s.squish.presence }

  validates :name_de, :name_en, presence: true, length: { maximum: 60 }
  validates :name_de, uniqueness: true
  validate :audience_known

  scope :ordered, -> { order(:position, :name_de) }

  def self.readable_by(user)
    return all if user.chat_organizer?
    return none if user.approval_pending?

    where("? = ANY(audience)", user.role)
      .where("NOT chat_rooms.restricted OR EXISTS (SELECT 1 FROM chat_memberships m WHERE m.chat_room_id = chat_rooms.id AND m.user_id = ?)", user.id)
  end

  def readable_by?(user)
    return false unless user
    return false if user.approval_pending? && !user.chat_organizer?

    user.chat_organizer? || (audience.include?(user.role) && (!restricted? || memberships.exists?(user_id: user.id)))
  end

  def writable_by?(user) = readable_by?(user) && (user.chat_organizer? || !organizers_only? || led_by?(user))

  # Teamleiter dieser Gruppe: schreiben immer, löschen Nachrichten und verwalten die Mitglieder.
  def led_by?(user) = user.present? && lead_user_ids.include?(user.id)

  def lead_user_ids = @lead_user_ids ||= memberships.where(lead: true).pluck(:user_id)

  # Neue Helfer in diese Gruppe einladen: deren Teamleiter sowie Konten mit dem Recht "Helfer".
  def invitable_by?(user)
    user.present? && restricted? && audience.include?("helper") && (led_by?(user) || user.can?(:helpers))
  end

  # Helfer-Kontakte der verbundenen Kategorie (z. B. "Stream" für die Gruppe "Streaming").
  def team_contacts = contact_category ? HelperContact.where(category: contact_category) : HelperContact.none

  def manages_contacts?(user) = contact_category.present? && invitable_by?(user)

  def name(locale = I18n.locale) = locale.to_s == "de" ? name_de : name_en

  def description(locale = I18n.locale)
    locale.to_s == "de" ? description_de.presence || description_en : description_en.presence || description_de
  end

  # { room_id => Anzahl ungelesener Nachrichten anderer } für die angegebenen Kanäle.
  def self.unread_counts(user, rooms = readable_by(user))
    ChatMessage.where(chat_room_id: rooms.map(&:id))
               .where("chat_messages.user_id IS DISTINCT FROM ?", user.id)
               .joins(sanitize_sql_array([
                 "LEFT JOIN chat_reads ON chat_reads.chat_room_id = chat_messages.chat_room_id AND chat_reads.user_id = ?", user.id
               ]))
               .where("chat_messages.id > COALESCE(chat_reads.last_read_message_id, 0)")
               .group(:chat_room_id).count
  end

  def mark_read!(user)
    last_id = messages.maximum(:id) or return

    ChatRead.upsert({ chat_room_id: id, user_id: user.id, last_read_message_id: last_id },
                    unique_by: %i[chat_room_id user_id])
  end

  private
    def audience_known
      errors.add(:audience, :inclusion) if (audience - AUDIENCES).any?
    end
end
