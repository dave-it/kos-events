# Trainingstermine aus dem Kalender heraus eintragen und ändern: Trainer (eigene) und Team mit dem Recht "trainings".
class CalendarSessionsController < ApplicationController
  layout :public_or_app_layout
  before_action :require_trainer
  before_action :set_session, only: %i[show edit update cancel]

  def new
    day = Date.iso8601(params[:day]) rescue nil
    start = day ? day.in_time_zone.change(hour: 17) : 1.day.from_now.change(hour: 17, min: 0)
    @session = TrainingSession.new(starts_at: start)
  end

  def create
    @session = TrainingSession.new(session_params.merge(created_by: current_user))
    @repeat_weeks = params[:repeat_weeks].to_i
    return render :new, status: :unprocessable_entity unless @session.valid?

    count = @session.save_series!(@repeat_weeks)
    redirect_to calendar_for(@session), notice: t("flash.trainings.created", count: count)
  end

  # Wer kommt: nur Namen, keine Kontaktdaten.
  def show
    @bookings = @session.bookings.includes(:rider).sort_by { |b| b.rider.name.downcase }
  end

  def edit
  end

  def update
    if @session.update(session_params)
      redirect_to calendar_for(@session), notice: t("flash.trainings.saved")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def cancel
    return redirect_to calendar_for(@session), alert: t("flash.trainings.already_cancelled") if @session.cancelled?

    notified = @session.cancel_and_notify!
    redirect_to calendar_for(@session), notice: t("flash.trainings.session_cancelled", count: notified)
  end

  private
    def require_trainer
      head :forbidden unless current_user.can_add_trainings?
    end

    def set_session
      @session = TrainingSession.find(params[:id])
      head :forbidden unless current_user.can_edit_training?(@session)
    end

    def calendar_for(session) = training_calendar_path(month: session.starts_at.strftime("%Y-%m"))

    def session_params
      params.expect(training_session: %i[starts_at ends_at capacity note published])
    end
end
