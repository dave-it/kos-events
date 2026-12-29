# Offene Registrierung für Fahrer und Erziehungsberechtigte.
# Botschutz ohne Fremddienst: unsichtbares Feld, Mindestzeit, Ratenbegrenzung und Bestätigung per E-Mail.
class SignupsController < ApplicationController
  layout "auth"
  allow_unauthenticated_access
  MIN_SECONDS = 3

  rate_limit to: 5, within: 10.minutes, only: :create, name: "signup",
             with: -> { redirect_to new_signup_path, alert: I18n.t("flash.try_again_later") }
  rate_limit to: 10, within: 10.minutes, only: :update, name: "confirm",
             with: -> { redirect_to new_session_path, alert: I18n.t("flash.try_again_later") }
  # Höchstens drei Mails je Adresse und Stunde, damit niemand fremde Postfächer füllt.
  rate_limit to: 3, within: 1.hour, only: :create, name: "address",
             by: -> { params[:email].to_s.strip.downcase },
             with: -> { redirect_to new_session_path, notice: I18n.t("flash.signups.sent") }

  before_action :require_open
  before_action :set_email, only: %i[show update]

  def new
    @started = started_token
  end

  def create
    email = params[:email].to_s.strip.downcase
    return redirect_to new_signup_path, alert: t("flash.signups.invalid_email") unless email.match?(URI::MailTo::EMAIL_REGEXP)

    unless bot?
      mail = User.exists?(email_address: email) ? :existing : :confirm
      SignupMailer.public_send(mail, email, I18n.locale.to_s).deliver_later
    end
    redirect_to new_session_path, notice: t("flash.signups.sent")
  end

  def show
    @signup = Signup.new(email: @email)
  end

  def update
    @signup = Signup.new(params.permit(:firstname, :lastname, :birthday, :nation, :rides, :password, :password_confirmation).merge(email: @email))
    if (user = @signup.save)
      start_new_session_for user
      redirect_to (user.family.any? ? hub_path : new_child_path), notice: t("flash.signups.welcome")
    else
      render :show, status: :unprocessable_entity
    end
  end

  private
    def require_open
      redirect_to new_session_path, alert: t("flash.sessions.closed") unless Rails.configuration.x.login_open
    end

    def set_email
      @email = Signup.email_from(params[:token])
      return redirect_to new_signup_path, alert: t("flash.signups.expired") unless @email

      redirect_to new_session_path, notice: t("flash.signups.exists") if User.exists?(email_address: @email)
    end

    def started_token = Signup.verifier.generate(Time.current.to_i, purpose: :started, expires_in: 2.hours)

    # Menschen lassen das versteckte Feld leer und brauchen länger als ein paar Sekunden.
    def bot?
      started = Signup.verifier.verified(params[:started].to_s, purpose: :started)
      params[:website].present? || started.nil? || Time.current.to_i - started < (Rails.env.test? ? 0 : MIN_SECONDS)
    end
end
