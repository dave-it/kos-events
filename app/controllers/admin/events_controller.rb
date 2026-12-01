module Admin
  class EventsController < BaseController
    require_permission :lineup, :events, only: :index
    require_permission :lineup, only: :show
    require_permission :events, only: %i[new create edit update destroy]
    before_action :set_event, only: %i[show edit update destroy]

    def index
      @events = Event.order(starts_at: :desc)
    end

    def show
      @lineup = Lineup.new(@event, params[:category])
      respond_to do |format|
        format.html
        format.csv do
          scope = @lineup.all? ? "alle" : @lineup.category.name.parameterize
          send_data @lineup.to_csv, type: "text/csv", filename: "#{@event.name.parameterize}-#{scope}-lineup.csv"
        end
      end
    end

    def new
      @event = Event.new(starts_at: Time.current.change(hour: 10))
    end

    def create
      @event = Event.new(event_params)
      if @event.save
        redirect_to admin_event_path(@event), notice: t("flash.events.created")
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      Event::WAIVER_TEMPLATES.each { |name| @event.public_send(name).purge if params["remove_#{name}"] == "1" }
      if @event.update(event_params)
        redirect_to admin_event_path(@event), notice: t("flash.events.saved")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @event.destroy
      redirect_to admin_events_path, notice: t("flash.events.deleted"), status: :see_other
    end

    private
      def set_event = @event = Event.find(params[:id])

      def event_params
        params.expect(event: %i[name location description starts_at ends_at published info_de info_en registration_url registration_deadline atsx_event_id] + Event::WAIVER_TEMPLATES)
      end
  end
end
