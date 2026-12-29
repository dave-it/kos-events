# Löscht Daten, deren Speicherdauer laut Datenschutzerklärung abgelaufen ist.
# Läuft täglich (config/recurring.yml). Fristen und Text nur gemeinsam ändern.
class DataRetentionJob < ApplicationJob
  CHAT_MESSAGES = 12.months
  SIGN_INS = 12.months # Anmeldungen samt IP-Adresse und Browser-Kennung
  OPEN_INVITATIONS = 12.months # nicht angenommene Einladungen
  HELPER_CONTACTS = 24.months # Kontakte ohne Konto, ohne Anfrage oder Einsatz in dieser Zeit
  EMAIL_LOGS = 12.months # Mail-Protokoll
  TRAININGS = 3.years # Trainingstermine samt Anmeldungen, gerechnet ab Ende des Termins
  WAIVER_UPLOADS = 3.years # hochgeladene Verzichtserklärungen, gerechnet ab Ende des Events

  def perform(now: Time.current)
    ChatMessage.where(created_at: ...(now - CHAT_MESSAGES)).in_batches.delete_all
    Session.where(created_at: ...(now - SIGN_INS)).in_batches.delete_all
    Invitation.where(accepted_at: nil, created_at: ...(now - OPEN_INVITATIONS)).in_batches.delete_all
    EmailLog.where(created_at: ...(now - EMAIL_LOGS)).in_batches.delete_all
    HelperContact.stale(now - HELPER_CONTACTS).find_each(&:destroy)
    TrainingSession.where(ends_at: ...(now - TRAININGS)).find_each do |session|
      # Verbrauchtes Guthaben bleibt verbraucht, auch wenn die Anmeldung gelöscht wird.
      session.bookings.where.not(training_pass_id: nil).includes(:training_pass).each do |booking|
        booking.training_pass.decrement!(:credits) if booking.training_pass.credits && !session.cancelled?
      end
      session.destroy
    end
    WaiverUpload.joins(:event).where("COALESCE(events.ends_at, events.starts_at) < ?", now - WAIVER_UPLOADS).find_each(&:destroy)
  end
end
