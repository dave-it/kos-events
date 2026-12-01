# Rückmeldung eines Kontakts zu einem Event: Anfrage, Zusage und Verfügbarkeit je Renntag.
class HelperParticipation < ApplicationRecord
  DAY_STATUSES = %w[yes no maybe contacted].freeze

  belongs_to :event
  belongs_to :helper_contact
  belongs_to :contacted_by, class_name: "User", optional: true

  enum :request_status, { open: "open", contacted: "contacted", maybe: "maybe", accepted: "accepted", declined: "declined" },
       default: :open, prefix: :request

  validates :helper_contact_id, uniqueness: { scope: :event_id }
  validates :friday_status, :saturday_status, inclusion: { in: DAY_STATUSES }, allow_nil: true
end
