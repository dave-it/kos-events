class Event < ApplicationRecord
  # Reihenfolge ist wichtig: Anmeldungen zuerst entfernen, denn Kategorien mit Anmeldungen lassen sich nicht löschen.
  has_many :waiver_uploads, dependent: :destroy
  has_many :helper_participations, dependent: :destroy
  has_many :helper_assignments, dependent: :destroy
  has_many :registrations, dependent: :destroy
  has_many :categories, -> { order(:position, :name) }, dependent: :destroy
  has_many :riders, through: :registrations
  has_many :heats, through: :categories

  # Vorlagen der Verzichtserklärung (PDF): Erwachsene und unter 18, jeweils Deutsch und Englisch.
  WAIVER_TEMPLATES = %i[waiver_adult_de waiver_adult_en waiver_junior_de waiver_junior_en].freeze
  WAIVER_TEMPLATES.each { |name| has_one_attached name }

  validates :name, :starts_at, presence: true
  validates :registration_url, format: { with: /\Ahttps?:\/\/\S+\z/ }, allow_blank: true
  validate :ends_after_start
  validate :waiver_templates_are_pdf

  scope :published, -> { where(published: true) }
  scope :upcoming, -> { where("starts_at >= ?", Time.current.beginning_of_day).order(:starts_at) }
  scope :past, -> { where("starts_at < ?", Time.current.beginning_of_day).order(starts_at: :desc) }

  def info(locale = I18n.locale)
    (locale.to_s == "de" ? info_de.presence || info_en : info_en.presence || info_de)
  end

  def registration_open?
    registration_url.present? && (registration_deadline.nil? || registration_deadline.future?)
  end

  # Passende Vorlage: Junioren-Fassung, wenn der Fahrer in einer Junioren-Kategorie startet.
  # Fassung für unter 18 bei Junioren-Kategorien, in der Sprache des Fahrers (sonst in der anderen).
  def waiver_template_for(registrations, locale = I18n.locale)
    kind = registrations.any? { |r| r.category.juniors? } ? "junior" : "adult"
    languages = [ locale.to_s, "en", "de" ].uniq & %w[de en]
    languages.filter_map { |lang| public_send("waiver_#{kind}_#{lang}") }.find(&:attached?)
  end

  private
    def waiver_templates_are_pdf
      WAIVER_TEMPLATES.each do |name|
        file = public_send(name)
        next unless file.attached?

        errors.add(name, :wrong_type) unless file.blob.content_type == "application/pdf"
        errors.add(name, :too_large) if file.blob.byte_size > WaiverUpload::MAX_SIZE
      end
    end

    def ends_after_start
      errors.add(:ends_at, :after_start) if ends_at && starts_at && ends_at < starts_at
    end
end
