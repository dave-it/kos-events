# Unterschriebene Verzichtserklärung eines Fahrers für ein Event (PDF oder Foto).
# Status: pending (wartet auf das Team), confirmed, rejected (Fahrer soll neu hochladen).
class WaiverUpload < ApplicationRecord
  MAX_SIZE = 10.megabytes
  CONTENT_TYPES = %w[application/pdf image/jpeg image/png image/webp image/heic image/heif].freeze
  INLINE_TYPES = %w[application/pdf image/jpeg image/png image/webp].freeze

  belongs_to :rider
  belongs_to :event
  belongs_to :reviewed_by, class_name: "User", optional: true
  has_one_attached :file

  enum :status, { pending: "pending", confirmed: "confirmed", rejected: "rejected" }, default: :pending

  validate :acceptable_file

  scope :to_review, -> { pending }

  # Neue Datei vom Fahrer: ersetzt die alte und setzt den Status zurück.
  def replace_file(upload)
    self.file = upload
    self.status = :pending
    self.note = nil
    self.reviewed_by = nil
    self.reviewed_at = nil
  end

  # Team bestätigt: der Waiver gilt für alle Anmeldungen des Fahrers im Event als unterschrieben.
  def confirm!(by:)
    transaction do
      update!(status: :confirmed, reviewed_by: by, reviewed_at: Time.current, note: nil)
      event.registrations.where(rider_id: rider_id, waiver_signed_at: nil).update_all(waiver_signed_at: Time.current)
    end
  end

  def reject!(by:, note: nil)
    transaction do
      update!(status: :rejected, reviewed_by: by, reviewed_at: Time.current, note: note.presence)
      event.registrations.where(rider_id: rider_id).update_all(waiver_signed_at: nil)
    end
  end

  def inline? = INLINE_TYPES.include?(file.content_type)

  private
    def acceptable_file
      return errors.add(:file, :blank) unless file.attached?

      errors.add(:file, :too_large) if file.blob.byte_size > MAX_SIZE
      errors.add(:file, :wrong_type) unless CONTENT_TYPES.include?(file.blob.content_type)
    end
end
