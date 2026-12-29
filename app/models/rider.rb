class Rider < ApplicationRecord
  include HasContact

  belongs_to :user, optional: true
  # Kinderprofile hängen am Konto einer erziehungsberechtigten Person.
  belongs_to :guardian_user, class_name: "User", optional: true
  has_many :invitations, dependent: :destroy
  has_many :registrations, dependent: :restrict_with_error
  has_many :waiver_uploads, dependent: :destroy
  has_many :training_bookings, dependent: :destroy
  has_many :training_passes, dependent: :nullify # Zahlungsunterlagen bleiben

  # Mitgliedschaft bei Ice Cross Austria (pflegt das Team). Ohne Ablaufdatum gilt sie unbefristet.
  MEMBERSHIPS = %w[none regular supporting].freeze

  normalizes :email, with: ->(e) { e.strip.downcase }

  validates :firstname, :lastname, presence: true
  validates :membership, inclusion: { in: MEMBERSHIPS }
  validates :locale, inclusion: { in: ->(_) { I18n.available_locales.map(&:to_s) } }
  validates :email, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
  validates :email, presence: true, on: :create, unless: :guardian_user
  validates :birthday, presence: true, on: :child
  validate :child_is_minor, on: :child

  scope :publicly_visible, -> { where(public_profile: true) }

  before_save :track_public_consent, if: :public_profile_changed?

  def name = "#{firstname} #{lastname}"

  # Wohin Nachrichten gehen: bei Kindern ohne eigene Adresse an die erziehungsberechtigte Person.
  def contact_email = email.presence || guardian_user&.email_address

  # :none (kein Mitglied), :active oder :expired.
  def membership_state(on: Date.current)
    return :none if membership == "none"

    membership_until && membership_until < on ? :expired : :active
  end

  def registered? = user.present?

  ADULT_AGE = 18

  # Ohne Geburtstag gilt ein Fahrer aus Datenschutzgründen als minderjährig.
  def minor?(on: Date.current)
    return true if birthday.blank?

    age = on.year - birthday.year
    age -= 1 if on < birthday + age.years
    age < ADULT_AGE
  end

  # Name und Nation erscheinen in Ergebnissen immer, außer bei Minderjährigen
  # ohne Zustimmung.
  def public_name_visible?(on: Date.current) = !minor?(on: on) || public_profile?

  def public_name(on: Date.current)
    return name if public_name_visible?(on: on)

    "#{firstname.first}. #{lastname.first}."
  end

  def public_nation(on: Date.current)
    nation if public_name_visible?(on: on)
  end

  # Legt eine neue Einladung an und macht ältere offene Einladungen ungültig.
  def invite!(by:)
    transaction do
      invitations.pending.update_all(expires_at: Time.current)
      invitations.create!(email: email, invited_by: by)
    end
  end

  private
    def child_is_minor
      errors.add(:birthday, :not_minor) if birthday && !minor?
    end

    # Zeitpunkt der Zustimmung festhalten, bei Widerruf löschen (DSGVO-Nachweis).
    def track_public_consent
      self.public_profile_consented_at = public_profile? ? Time.current : nil
    end
end
