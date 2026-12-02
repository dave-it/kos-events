# Eintrag im Mail-Protokoll. "sent" heißt: vom Mailserver angenommen, nicht: beim Empfänger angekommen.
# Der Inhalt wird nie gespeichert. Aufbewahrung: siehe DataRetentionJob.
class EmailLog < ApplicationRecord
  STATUSES = %w[sent failed].freeze

  validates :recipient, :kind, presence: true
  validates :status, inclusion: { in: STATUSES }

  scope :recent, -> { order(created_at: :desc, id: :desc) }
  scope :failed, -> { where(status: "failed") }
  scope :search, ->(q) {
    next all if q.blank?

    pattern = "%#{sanitize_sql_like(q.strip.downcase)}%"
    where("LOWER(CONCAT_WS(' ', recipient, subject, kind)) LIKE ?", pattern)
  }

  # Schreibt einen Eintrag. Ein Fehler beim Protokollieren darf den Versand nie stören.
  def self.record(kind:, mail:, error: nil)
    create!(kind: kind, recipient: Array(mail.to).join(", "), subject: mail.subject.to_s.truncate(250),
            message_id: mail.message_id, status: error ? "failed" : "sent",
            error: error && "#{error.class}: #{error.message}".truncate(250))
  rescue StandardError => e
    Rails.logger.error("EmailLog nicht gespeichert: #{e.class}: #{e.message}")
    nil
  end

  def failed? = status == "failed"
end
