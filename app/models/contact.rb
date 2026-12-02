# Eine Person (oder Organisation). Fahrerprofil (Rider) und Helferprofil (HelperContact) hängen daran;
# ein Kontakt ohne Profil dient nur der Verwaltung. Die Profile übertragen Name, E-Mail und Telefon
# beim Speichern auf den Kontakt.
class Contact < ApplicationRecord
  class MergeNotPossible < StandardError; end

  belongs_to :user, optional: true
  has_one :rider
  has_one :helper_contact

  normalizes :email, with: ->(email) { email.to_s.strip.downcase.presence }
  normalizes :first_name, :last_name, :title, :phone, with: ->(value) { value.to_s.squish.presence }

  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true, allow_nil: true
  validate :needs_a_name

  scope :ordered, -> { order(Arel.sql("LOWER(COALESCE(contacts.last_name, contacts.title, ''))"), Arel.sql("LOWER(COALESCE(contacts.first_name, ''))")) }

  def name = [ first_name, last_name ].compact_blank.join(" ").presence || title

  # Das Benutzerkonto der Person, egal über welches Profil es entstanden ist.
  def account = rider&.user || helper_contact&.user || user

  def admin_only? = rider.nil? && helper_contact.nil?

  # Hängt ein Profil an seinen Kontakt (bestehender mit gleicher E-Mail, sonst neuer) und überträgt die Angaben.
  def self.attach!(profile)
    kind = profile.is_a?(Rider) ? :rider : :helper_contact
    contact = profile.contact_id && find_by(id: profile.contact_id)
    if contact.nil? && profile.email.present?
      candidate = find_by(email: profile.email.strip.downcase)
      contact = candidate if candidate && candidate.public_send(kind).nil?
    end
    contact ||= new
    contact.take_over(profile)
    contact.save!
    profile.update_columns(contact_id: contact.id) if profile.contact_id != contact.id
    contact
  end

  def take_over(profile)
    if profile.is_a?(Rider)
      self.first_name = profile.firstname
      self.last_name = profile.lastname
    else
      # Der Name aus dem Fahrerprofil hat Vorrang vor dem aus der Helferliste.
      unless persisted? && Rider.exists?(contact_id: id)
        self.first_name = profile.first_name
        self.last_name = profile.last_name
      end
      self.title = profile.title
      self.phone = profile.phone if profile.phone.present?
    end

    address = profile.email.to_s.strip.downcase.presence
    self.email = address if address && !Contact.where.not(id: id).exists?(email: address)
    self.user_id = profile.user_id if profile.user_id && !Contact.where.not(id: id).exists?(user_id: profile.user_id)
  end

  def destroy_if_orphaned
    reload
    destroy if rider.nil? && helper_contact.nil? && user_id.nil? && note.blank?
  end

  # Zusammenführen geht nur, wenn sich nichts widerspricht: höchstens ein Profil je Art und ein Konto.
  def mergeable_with?(other)
    other.id != id && !(rider && other.rider) && !(helper_contact && other.helper_contact) &&
      !(account && other.account && account != other.account)
  end

  def absorb!(other)
    raise MergeNotPossible unless mergeable_with?(other)

    transaction do
      other.rider&.update_columns(contact_id: id)
      other.helper_contact&.update_columns(contact_id: id)
      kept = { email: email || other.email, phone: phone || other.phone, title: title || other.title,
               user_id: user_id || other.user_id, note: [ note, other.note ].compact_blank.join("\n").presence }
      Contact.find(other.id).destroy!
      reload.update!(kept)
    end
  end

  # Vergleichsform eines Namens: ohne Akzente, Satzzeichen und Groß-/Kleinschreibung, Reihenfolge egal.
  def self.name_key(name)
    name.to_s.unicode_normalize(:nfkd).gsub(/\p{Mn}/, "").downcase.scan(/[a-z0-9]+/).sort.join(" ").presence
  end

  # Mögliche Dubletten (gleicher Name), die das Team noch nicht entschieden hat.
  def self.duplicate_pairs(scope = all)
    dismissed = ContactDistinctPair.pluck(:first_id, :second_id).to_set
    scope.includes(rider: :user, helper_contact: :user).to_a
         .group_by { |contact| name_key(contact.name) }.except(nil).values
         .flat_map { |group| group.sort_by(&:id).combination(2).to_a }
         .reject { |a, b| dismissed.include?([ a.id, b.id ]) }
         .sort_by { |a, _| a.name.to_s.downcase }
  end

  private
    def needs_a_name
      errors.add(:base, :name_missing) if name.blank?
    end
end
