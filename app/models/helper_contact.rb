# Kontakt einer Helferin oder eines Helfers. Nicht jeder Kontakt hat ein Konto (user), die meisten
# bekommen eines. Enthält personenbezogene Daten: Sichtbar nur für Admins, Subadmins mit dem Recht
# "Helfer" und Teamleiter (siehe User#can_view_helper_contacts?).
class HelperContact < ApplicationRecord
  include HasContact

  OWN_CRAMPONS = %w[yes no unknown].freeze

  belongs_to :user, optional: true
  has_many :participations, class_name: "HelperParticipation", dependent: :destroy
  has_many :assignments, class_name: "HelperAssignment", dependent: :nullify

  normalizes :email, with: ->(email) { email.to_s.strip.downcase.presence }
  normalizes :phone, with: ->(phone) { phone.to_s.squish.presence }
  normalizes :first_name, :last_name, :title, :category, :crampon_size, with: ->(value) { value.to_s.squish.presence }

  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
  validates :email, uniqueness: { case_sensitive: false }, allow_nil: true
  validates :own_crampons, inclusion: { in: OWN_CRAMPONS }
  validate :needs_a_name

  scope :ordered, -> { order(Arel.sql("LOWER(COALESCE(last_name, title, ''))"), Arel.sql("LOWER(COALESCE(first_name, ''))")) }
  # Kontakte ohne Konto, die seit dem Stichtag nicht mehr angefragt oder eingesetzt wurden.
  scope :stale, ->(cutoff) {
    where(user_id: nil).where(created_at: ...cutoff)
      .where.not(id: HelperParticipation.joins(:event).where("events.starts_at >= ?", cutoff).select(:helper_contact_id))
      .where.not(id: HelperAssignment.joins(:event).where("events.starts_at >= ?", cutoff).where.not(helper_contact_id: nil).select(:helper_contact_id))
  }
  scope :search, ->(q) {
    next all if q.blank?

    pattern = "%#{sanitize_sql_like(q.strip.downcase)}%"
    where("LOWER(CONCAT_WS(' ', first_name, last_name, title, email, phone, category)) LIKE ?", pattern)
  }

  def name = [ first_name, last_name ].compact_blank.join(" ").presence || title
  def account? = user_id.present?

  # Verknüpft Kontakte mit Konten, deren E-Mail-Adresse übereinstimmt (z. B. nach einer Einladung).
  def self.link_accounts!(scope = where(user_id: nil).where.not(email: nil))
    scope.find_each do |contact|
      user = User.find_by("LOWER(email_address) = ?", contact.email)
      contact.update_columns(user_id: user.id) if user && !exists?(user_id: user.id)
    end
  end

  private
    def needs_a_name
      errors.add(:base, :name_missing) if name.blank?
    end
end
