class Invitation < ApplicationRecord
  EXPIRES_IN = 14.days
  ROLES = %w[rider staff subadmin helper visitor].freeze

  belongs_to :rider, optional: true
  belongs_to :invited_by, class_name: "User"

  has_secure_token :token
  normalizes :chat_room_ids, :lead_chat_room_ids, with: ->(ids) { Array(ids).compact_blank.map(&:to_i) }

  before_validation :set_expiry, on: :create

  validates :email, presence: true
  validates :role, inclusion: { in: ROLES }
  validates :rider, presence: true, if: -> { role == "rider" }
  validates :locale, inclusion: { in: ->(_) { I18n.available_locales.map(&:to_s) } }

  scope :pending, -> { where(accepted_at: nil).where("expires_at > ?", Time.current) }

  def self.find_pending(token)
    pending.find_by(token: token)
  end

  def accepted? = accepted_at.present?

  # Aus der Gruppe heraus zurückziehen lässt sich nur eine Einladung, die ausschließlich für diese Gruppe ist,
  # und zwar von der Person, die sie verschickt hat, oder mit dem Recht "Helfer".
  def withdrawable_in?(room, by:)
    role == "helper" && chat_room_ids == [ room.id ] && (invited_by_id == by.id || by.can?(:helpers))
  end

  # Sprache der Einladung: die des Fahrers, sonst die beim Anlegen gewählte.
  def language = rider&.locale || locale

  # Legt den Account mit der eingeladenen Rolle an. Fahrer werden mit ihrem Rider verknüpft.
  def accept!(password:, password_confirmation:)
    transaction do
      user = User.new(email_address: email, password: password,
                      password_confirmation: password_confirmation, role: role)
      user.permissions = permissions & User::PERMISSIONS if role == "subadmin"
      user.save!
      rider&.update!(user: user)
      HelperContact.link_accounts!(HelperContact.where(email: user.email_address.downcase, user_id: nil))
      join_chat_groups(user)
      update!(accepted_at: Time.current)
      user
    end
  end

  # Eingeschränkte Chat-Kanäle (Untergruppen), die bei der Einladung gewählt wurden.
  def chat_rooms = ChatRoom.where(id: chat_room_ids, restricted: true).where("? = ANY(audience)", role)

  private
    # Die gewählten Gruppen, dazu die Gruppe zur Kategorie des Helfer-Kontakts; vorgemerkte Teamleitung gilt sofort.
    def join_chat_groups(user)
      rooms = chat_rooms.to_a
      category = user.helper_role? && user.helper_contact&.category
      rooms |= ChatRoom.where(restricted: true, contact_category: category).where("? = ANY(audience)", user.role).to_a if category
      rooms.each do |room|
        membership = room.memberships.find_or_create_by!(user: user)
        membership.update!(lead: true) if lead_chat_room_ids.include?(room.id)
      end
    end

    def set_expiry
      self.expires_at ||= EXPIRES_IN.from_now
    end
end
