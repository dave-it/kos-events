class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_one :rider, dependent: :nullify
  has_many :chat_messages, dependent: :nullify
  has_many :chat_reads, dependent: :delete_all
  has_many :push_subscriptions, dependent: :destroy
  has_many :chat_memberships, dependent: :delete_all

  # Eigener ATSX-Zugang von Team-Konten (Benutzername und Passwort für data.atsx.org).
  # Das Passwort liegt verschlüsselt in der Datenbank, siehe config/initializers/active_record_encryption.rb.
  encrypts :atsx_password
  normalizes :atsx_username, with: ->(name) { name.strip.presence }

  def atsx_configured? = atsx_username.present? && atsx_password.present?

  # staff = Organisatoren, helper = Helfer beim Weltcup-Event, visitor = Besucher.
  enum :role, { rider: "rider", staff: "staff", helper: "helper", visitor: "visitor" }, default: :rider, suffix: :role

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true, uniqueness: true
  validates :password, length: { minimum: 8 }, allow_nil: true

  # Solange der Login gesperrt ist, kommt nur das Team hinein.
  def login_allowed? = staff_role? || Rails.configuration.x.login_open

  NOTIFICATION_CATEGORIES = %i[announcements chat].freeze
  NOTIFICATION_CHANNELS = %i[push email].freeze

  # Will der User diese Art Mitteilung (:announcements, :chat) über diesen Kanal (:push, :email)?
  def wants?(category, channel) = public_send("notify_#{category}_#{channel}")

  # Sprache für Benachrichtigungen: Fahrer nach Profil, sonst die Standardsprache.
  def notification_locale = rider&.locale || I18n.default_locale

  # Fahrer mit Profil und Organisatoren haben den vollen App-Bereich.
  def member? = staff_role? || (rider_role? && rider.present?)

  # Alle, die die App mit Chat nutzen: Mitglieder und Helfer (Besucher nicht).
  def app_user? = member? || helper_role?

  # Name im Chat: Fahrer nur mit abgekürztem Nachnamen (Schutz von Minderjährigen).
  def display_name
    return "#{rider.firstname} #{rider.lastname.first}." if rider_role? && rider

    email_address.split("@").first.split(/[._-]+/).map(&:capitalize).join(" ")
  end
end
