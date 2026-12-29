class TrainingMailer < ApplicationMailer
  def cancelled(session, rider)
    @session = session
    @rider = rider

    I18n.with_locale(rider.locale) do
      mail to: rider.contact_email, subject: t(".subject", date: l(session.starts_at.to_date, format: :long))
    end
  end
end
