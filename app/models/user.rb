class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_one :rider, dependent: :nullify
  has_many :children, -> { order(:birthday, :id) }, class_name: "Rider", foreign_key: :guardian_user_id, dependent: :nullify
  has_many :chat_messages, dependent: :nullify
  has_many :chat_reads, dependent: :delete_all
  has_many :push_subscriptions, dependent: :destroy
  has_many :chat_memberships, dependent: :delete_all
  has_one :helper_contact, dependent: :nullify

  # Eigener ATSX-Zugang von Team-Konten (Benutzername und Passwort für data.atsx.org).
  # Das Passwort liegt verschlüsselt in der Datenbank, siehe config/initializers/active_record_encryption.rb.
  encrypts :atsx_password
  normalizes :atsx_username, with: ->(name) { name.strip.presence }

  def atsx_configured? = atsx_username.present? && atsx_password.present?

  # Zugang zum Athleten-WLAN (WPA-Enterprise, RADIUS am Router vor Ort). Das Passwort wird erzeugt,
  # liegt verschlüsselt in der Datenbank und hat nichts mit dem App-Passwort zu tun.
  # Der Router holt die Zugänge selbst ab, siehe Router::WifiAccountsController.
  WIFI_SSID = "icecross_athletes"
  WIFI_DOMAIN = "radius.ice-cross.at"
  WIFI_ALPHABET = (("a".."z").to_a + ("2".."9").to_a - %w[i l o]).freeze # ohne verwechselbare Zeichen

  encrypts :wifi_password

  def wifi? = wifi_username.present? && wifi_password.present?

  # Neues Passwort; der Benutzername bleibt, auch wenn sich später die E-Mail-Adresse ändert.
  def issue_wifi_access!
    password = Array.new(3) { Array.new(4) { WIFI_ALPHABET.sample(random: SecureRandom) }.join }.join("-")
    update!(wifi_username: wifi_username.presence || default_wifi_username, wifi_password: password, wifi_issued_at: Time.current)
  end

  def revoke_wifi_access! = update!(wifi_username: nil, wifi_password: nil, wifi_issued_at: nil)

  # staff = Organisatoren, helper = Helfer beim Weltcup-Event, visitor = Besucher.
  # staff = Admin (darf alles), subadmin = Team-Konto mit einstellbaren Rechten (siehe PERMISSIONS).
  enum :role, { rider: "rider", staff: "staff", subadmin: "subadmin", helper: "helper", visitor: "visitor" }, default: :rider, suffix: :role

  # Rechte eines Subadmins: lineup = Aufstellung, Check-in und ATSX-Abgleich; waivers = Verzichtserklärungen prüfen;
  # events = Events und Kategorien bearbeiten; trainings = Trainingstermine und Teilnehmer;
  # riders = Fahrer verwalten und einladen; pages = Webseiten-Texte;
  # chat = alle Chat-Kanäle lesen, Ankündigungen schreiben, Kanäle verwalten;
  # helpers = Helfer (und Besucher) einladen und entziehen.
  PERMISSIONS = %w[lineup waivers events trainings riders pages chat helpers].freeze
  SUBADMIN_DEFAULTS = %w[lineup waivers].freeze

  normalizes :permissions, with: ->(list) { Array(list).compact_blank.uniq }
  validate :permissions_known

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true, uniqueness: true
  validates :password, length: { minimum: 8 }, allow_nil: true

  # Solange der Login gesperrt ist, kommt nur das Team hinein.
  def login_allowed? = team? || Rails.configuration.x.login_open

  # Admin oder Subadmin: Zugang zum Team-Bereich (auch solange die Anmeldung für andere gesperrt ist).
  def team? = staff_role? || subadmin_role?

  # Darf das Konto dieses Recht nutzen? Admins dürfen alles, Subadmins nur die ausgewählten.
  def can?(permission) = staff_role? || (subadmin_role? && permissions.include?(permission.to_s))

  # Teamleiter: leitet mindestens eine Chat-Gruppe.
  def team_lead? = chat_memberships.exists?(lead: true)

  # Kontaktliste der Helfer: Admins, Subadmins mit dem Recht "Helfer" und Teamleiter.
  def can_view_helper_contacts? = can?(:helpers) || team_lead?

  # Wie ein Organisator im Chat: alle Kanäle lesen, Ankündigungen schreiben, Nachrichten löschen.
  def chat_organizer? = can?(:chat)

  NOTIFICATION_CATEGORIES = %i[announcements chat].freeze
  NOTIFICATION_CHANNELS = %i[push email].freeze

  # Will der User diese Art Mitteilung (:announcements, :chat) über diesen Kanal (:push, :email)?
  def wants?(category, channel) = public_send("notify_#{category}_#{channel}")

  # Sprache für Benachrichtigungen: Fahrer nach Profil, sonst die Standardsprache.
  def notification_locale = rider&.locale || I18n.default_locale

  # Fahrer mit Profil und Organisatoren haben den vollen App-Bereich.
  # Selbst registrierte Konten erst nach der Freischaltung durch das Team (schützt Chat und Infos).
  def member? = staff_role? || (rider_role? && !approval_pending? && family.any?)

  # Eigenes Fahrerprofil und die der Kinder.
  def family = [ rider, *children ].compact

  # Alle, die die App mit Chat nutzen: Mitglieder und Helfer (Besucher nicht).
  def app_user? = member? || helper_role? || chat_organizer?

  # Trainingstermine: Team mit dem Recht "trainings" darf alle, Trainer ihre eigenen eintragen und ändern.
  def can_add_trainings? = can?(:trainings) || trainer?
  def can_edit_training?(session) = can?(:trainings) || (trainer? && session.created_by_id == id)

  # Voller Name für die Verwaltung: aus Fahrerprofil oder Helferkontakt, sonst aus der E-Mail-Adresse.
  def full_name = rider&.name || helper_contact&.name || Contact.find_by(user_id: id)&.name || display_name

  # Name im Chat: Fahrer nur mit abgekürztem Nachnamen (Schutz von Minderjährigen).
  def display_name
    return "#{rider.firstname} #{rider.lastname.first}." if rider_role? && rider

    email_address.split("@").first.split(/[._-]+/).map(&:capitalize).join(" ")
  end

  private
    # Die E-Mail-Adresse, sofern der Router alle Zeichen annimmt (z. B. kein "+").
    def default_wifi_username = email_address.match?(/\A[0-9a-zA-Z@._\-]{1,128}\z/) ? email_address : "ica-#{id}"

    def permissions_known
      errors.add(:permissions, :inclusion) if (permissions - PERMISSIONS).any?
    end
end
