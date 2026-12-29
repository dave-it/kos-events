# Offene Registrierung. Gespeichert wird erst, wenn die E-Mail-Adresse bestätigt ist: Bis dahin steckt
# sie nur im signierten Link. Formular: Konto (volljährig), optional gleich ein eigenes Fahrerprofil.
class Signup
  include ActiveModel::Model
  include ActiveModel::Attributes

  EXPIRES_IN = 24.hours
  ADULT_AGE = Rider::ADULT_AGE

  attribute :email, :string
  attribute :firstname, :string
  attribute :lastname, :string
  attribute :birthday, :date
  attribute :nation, :string
  attribute :rides, :boolean, default: false
  attribute :password, :string
  attribute :password_confirmation, :string

  validates :firstname, :lastname, :birthday, presence: true
  validates :password, length: { minimum: 8, maximum: 72 }, confirmation: true
  validates :password_confirmation, presence: true
  validate :adult

  def self.verifier
    ActiveSupport::MessageVerifier.new(Rails.application.key_generator.generate_key("signup"), url_safe: true, serializer: JSON)
  end

  def self.token_for(email) = verifier.generate(email, expires_in: EXPIRES_IN)
  def self.email_from(token) = verifier.verified(token.to_s)

  # Legt Konto, Kontakt und gegebenenfalls das Fahrerprofil an. Liefert das Konto oder nil.
  def save
    return unless valid?

    User.transaction do
      user = User.create!(email_address: email, password: password, password_confirmation: password_confirmation,
                          role: "rider", approval_pending: true)
      contact = Contact.find_by(email: user.email_address) || Contact.new(email: user.email_address)
      contact.first_name = firstname
      contact.last_name = lastname
      contact.user_id ||= user.id
      contact.save!
      link_rider(user)
      user
    end
  end

  private
    # Gibt es schon ein Fahrerprofil mit dieser Adresse (aus früheren Rennen), wird es übernommen;
    # ein minderjähriges als Kind dieses Kontos.
    def link_rider(user)
      rider = Rider.find_by(email: user.email_address, user_id: nil, guardian_user_id: nil)
      if rider&.birthday && rider.minor?
        rider.update!(guardian_user: user)
        rider = nil
      end

      if rider
        rider.update!(user: user)
      elsif rides && !Rider.exists?(email: user.email_address)
        Rider.create!(user: user, email: user.email_address, firstname: firstname, lastname: lastname,
                      birthday: birthday, nation: nation, locale: I18n.locale.to_s)
      end
    end

    def adult
      errors.add(:birthday, :too_young) if birthday && birthday > ADULT_AGE.years.ago.to_date
    end
end
