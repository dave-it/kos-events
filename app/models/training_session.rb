# Ein Trainingstermin auf der Strecke. Fahrer mit Konto melden sich im Hub an und ab;
# bezahlt wird außerhalb der App (Ticketshop oder vor Ort).
class TrainingSession < ApplicationRecord
  DURATION = 2.hours

  class NotBookable < StandardError; end

  has_many :bookings, class_name: "TrainingBooking", dependent: :destroy
  has_many :riders, through: :bookings
  belongs_to :created_by, class_name: "User", optional: true

  MAX_REPEATS = 20

  normalizes :note, with: ->(note) { note.to_s.squish.presence }

  before_validation :default_end

  validates :starts_at, :ends_at, presence: true
  validates :note, length: { maximum: 200 }
  validates :capacity, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validate :ends_after_start

  scope :upcoming, -> { where("ends_at >= ?", Time.current).order(:starts_at) }
  scope :past, -> { where("ends_at < ?", Time.current).order(starts_at: :desc) }
  scope :visible, -> { where(published: true) }

  def cancelled? = cancelled_at.present?

  # Legt den Termin an und wiederholt ihn wöchentlich zur selben Ortszeit (auch über die Zeitumstellung).
  # Liefert die Anzahl der angelegten Termine; der Termin selbst muss gültig sein.
  def save_series!(repeat_weeks = 0)
    weeks = repeat_weeks.to_i.clamp(0, MAX_REPEATS)
    transaction do
      (0..weeks).each do |week|
        copy = dup
        copy.starts_at = starts_at + week.weeks
        copy.ends_at = ends_at + week.weeks
        copy.save!
      end
    end
    weeks + 1
  end

  # Absagen und den Angemeldeten (nur bei künftigen Terminen) eine E-Mail schicken. Liefert deren Anzahl.
  def cancel_and_notify!
    cancel!
    recipients = starts_at.future? ? riders.to_a : []
    recipients.each { |rider| TrainingMailer.cancelled(self, rider).deliver_later }
    recipients.size
  end
  def booked_count = bookings.size
  def spots_left = capacity && [ capacity - booked_count, 0 ].max
  def full? = capacity.present? && booked_count >= capacity

  # Anmelden und Abmelden geht nur bis zum Beginn.
  def open? = published? && !cancelled? && starts_at.future?

  # Sperrt den Termin, damit nicht mehr angemeldet werden als Plätze da sind.
  # Mit paid: true braucht es eine Karte mit Guthaben (Fahrer buchen selbst, Online-Zahlung ist an).
  def book!(rider, paid: false)
    with_lock do
      bookings.reload
      existing = bookings.find_by(rider_id: rider.id)
      next existing if existing
      raise NotBookable, "closed" unless open?
      raise NotBookable, "full" if capacity && bookings.count >= capacity

      pass = nil
      if paid
        rider.lock! # das letzte Guthaben nicht für zwei Termine gleichzeitig verwenden
        pass = TrainingPass.usable_for(rider, self) or raise NotBookable, "unpaid"
      else
        pass = TrainingPass.usable_for(rider, self)
      end
      bookings.create!(rider: rider, training_pass: pass)
    end
  end

  def cancel!
    update!(cancelled_at: Time.current)
  end

  private
    def default_end
      self.ends_at ||= starts_at + DURATION if starts_at
    end

    def ends_after_start
      errors.add(:ends_at, :after_start) if starts_at && ends_at && ends_at <= starts_at
    end
end
