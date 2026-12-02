class ApplicationMailer < ActionMailer::Base
  # Rückmeldungen und Antworten (z. B. während der Beta-Phase).
  FEEDBACK = "info@ice-cross.at".freeze

  default from: ENV.fetch("MAIL_FROM", "no-reply@ice-cross.at")
  layout "mailer"

  # Jeder Versand (auch ein gescheiterter) kommt ins Mail-Protokoll.
  around_deliver :log_delivery

  private
    def log_delivery
      kind = "#{self.class.name.delete_suffix("Mailer").underscore}##{action_name}"
      begin
        yield
      rescue StandardError => e
        EmailLog.record(kind: kind, mail: message, error: e)
        raise
      end
      EmailLog.record(kind: kind, mail: message)
    end
end
