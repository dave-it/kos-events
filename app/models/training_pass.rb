# Bezahltes Guthaben eines Fahrers: Einzeltraining, 5er-Karte oder Saisonkarte.
# Verbraucht ist ein Guthaben, solange eine Anmeldung zu einem nicht abgesagten Termin daran hängt.
class TrainingPass < ApplicationRecord
  # Preise in Cent; gleich halten mit der Preisseite /preise.
  PRICES = {
    "child" => { "single" => 2000, "five" => 8100, "season" => 17000 },
    "adult" => { "single" => 4000, "five" => 16100, "season" => 33900 },
    "member" => { "single" => 3200, "five" => 12900, "season" => 27100 }
  }.freeze
  CREDITS = { "single" => 1, "five" => 5, "season" => nil }.freeze
  CHILD_UNTIL = 16
  # Abmelden mit Gutschrift nur bis so lange vor Beginn.
  CANCEL_DEADLINE = 24.hours

  belongs_to :rider, optional: true
  has_many :bookings, class_name: "TrainingBooking"

  validates :rider, presence: true, on: :create
  validates :kind, inclusion: { in: CREDITS.keys }
  validates :tier, inclusion: { in: PRICES.keys }

  scope :paid, -> { where.not(paid_at: nil).where(refunded_at: nil) }

  # Preisgruppe: Kinder unter 16, sonst reguläre Mitglieder, sonst Erwachsene. nil ohne Geburtsdatum.
  def self.tier_for(rider, on: Date.current)
    birthday = rider.birthday or return
    return "child" if on < birthday + CHILD_UNTIL.years
    return "member" if rider.membership == "regular" && rider.membership_state(on: on) == :active

    "adult"
  end

  # Die Saison ist der Winter: Eine Saisonkarte gilt bis zum nächsten 30. April.
  def self.season_end(from = Date.current) = Date.new(from.month >= 5 ? from.year + 1 : from.year, 4, 30)

  def self.build_for(rider, kind, session: nil)
    on = kind == "single" && session ? session.starts_at.to_date : Date.current
    tier = tier_for(rider, on: on)
    new(rider: rider, kind: kind, tier: tier, amount_cents: PRICES.dig(tier, kind), credits: CREDITS[kind],
        valid_until: (season_end if kind == "season"), requested_session_id: session&.id)
  end

  # Erste Karte, mit der dieser Termin bezahlt werden kann: zuerst die Saisonkarte, dann das älteste Guthaben.
  def self.usable_for(rider, session)
    passes = where(rider: rider).paid.order(:paid_at, :id).to_a
    passes.find { |p| p.season? && p.covers?(session) } || passes.find { |p| !p.season? && p.covers?(session) }
  end

  def season? = kind == "season"
  def paid? = paid_at.present? && refunded_at.nil?

  def covers?(session)
    return session.starts_at.to_date <= valid_until if season?

    remaining.positive?
  end

  def used = bookings.joins(:training_session).where(training_sessions: { cancelled_at: nil }).count
  def remaining = season? ? nil : [ credits - used, 0 ].max

  # Zahlung verbuchen (darf mehrfach kommen) und den gewünschten Termin buchen, falls noch Platz ist.
  def fulfill!(payment_intent)
    with_lock do
      next if paid_at

      update!(paid_at: Time.current, stripe_payment_intent: payment_intent)
      session = TrainingSession.visible.find_by(id: requested_session_id)
      begin
        session&.book!(rider)
      rescue TrainingSession::NotBookable
        # Ausgebucht oder vorbei: Das Guthaben bleibt für einen anderen Termin.
      end
    end
  end
end
