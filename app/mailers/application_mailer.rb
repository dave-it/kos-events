class ApplicationMailer < ActionMailer::Base
  # Rückmeldungen und Antworten (z. B. während der Beta-Phase).
  FEEDBACK = "info@ice-cross.at".freeze

  default from: ENV.fetch("MAIL_FROM", "no-reply@ice-cross.at")
  layout "mailer"
end
