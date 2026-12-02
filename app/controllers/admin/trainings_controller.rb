module Admin
  # Trainingstermine anlegen, ändern, absagen und Teilnehmer sehen.
  class TrainingsController < BaseController
    require_permission :trainings
    before_action :set_session, only: %i[show edit update cancel]

    MAX_REPEATS = 20

    def index
      @upcoming = TrainingSession.upcoming.includes(:bookings).to_a
      @past = TrainingSession.past.includes(:bookings).limit(30).to_a
    end

    def show
      @bookings = @session.bookings.includes(:rider).sort_by { |b| [ b.rider.lastname.downcase, b.rider.firstname.downcase ] }
    end

    def new
      @session = TrainingSession.new(starts_at: 1.day.from_now.change(hour: 17, min: 0))
    end

    def create
      @session = TrainingSession.new(session_params)
      @repeat_weeks = params[:repeat_weeks].to_i.clamp(0, MAX_REPEATS)
      return render :new, status: :unprocessable_entity unless @session.valid?

      # Wöchentliche Wiederholungen zur selben Ortszeit (auch über die Zeitumstellung hinweg).
      TrainingSession.transaction do
        (0..@repeat_weeks).each do |week|
          copy = @session.dup
          copy.starts_at = @session.starts_at + week.weeks
          copy.ends_at = @session.ends_at + week.weeks
          copy.save!
        end
      end
      redirect_to admin_trainings_path, notice: t("flash.trainings.created", count: @repeat_weeks + 1)
    end

    def edit
    end

    def update
      if @session.update(session_params)
        redirect_to admin_training_path(@session), notice: t("flash.trainings.saved")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    # Termin absagen: Angemeldete bekommen eine E-Mail.
    def cancel
      return redirect_to admin_training_path(@session), alert: t("flash.trainings.already_cancelled") if @session.cancelled?

      @session.cancel!
      riders = @session.starts_at.future? ? @session.riders.to_a : []
      riders.each { |rider| TrainingMailer.cancelled(@session, rider).deliver_later }
      redirect_to admin_training_path(@session), notice: t("flash.trainings.session_cancelled", count: riders.size)
    end

    private
      def set_session = @session = TrainingSession.find(params[:id])

      def session_params
        params.expect(training_session: %i[starts_at ends_at capacity note published])
      end
  end
end
