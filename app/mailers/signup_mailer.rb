class SignupMailer < ApplicationMailer
  def confirm(email, locale)
    I18n.with_locale(locale) do
      @url = confirm_signup_url(Signup.token_for(email))
      mail to: email, subject: t(".subject")
    end
  end

  # Für Adressen, die schon ein Konto haben: Das Formular verrät nicht, ob es eines gibt.
  def existing(email, locale)
    I18n.with_locale(locale) do
      @url = new_password_url
      mail to: email, subject: t(".subject")
    end
  end
end
