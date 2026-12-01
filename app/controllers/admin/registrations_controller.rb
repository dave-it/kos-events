module Admin
  class RegistrationsController < BaseController
    require_permission :lineup
    before_action :set_event
    before_action :set_lineup, only: %i[update check_in toggle check_in_all]

    def create
      registration = @event.registrations.new(registration_params)
      if registration.save
        redirect_to admin_event_path(@event, category: registration.category_id), notice: t("flash.registrations.created")
      else
        redirect_to admin_event_path(@event), alert: registration.errors.full_messages.to_sentence
      end
    end

    def update
      registration = @event.registrations.find(params[:id])
      if registration.update(params.expect(registration: [ :start_number ]))
        respond_with_row registration
      else
        message = registration.errors.full_messages.to_sentence
        respond_with_row registration.reload, alert: message
      end
    end

    def check_in
      registration = @event.registrations.find(params[:id])
      registration.toggle!("checked_in")
      respond_with_row registration
    end

    # Gebühr, Verzichtserklärung, Lizenz und Check-in per Klick umschalten.
    def toggle
      registration = @event.registrations.find(params[:id])
      return head :unprocessable_entity unless Registration::TOGGLES.include?(params[:field])

      registration.toggle!(params[:field])
      respond_with_row registration
    rescue ArgumentError
      respond_with_row registration.reload, alert: t("flash.registrations.not_changeable")
    end

    def check_in_all
      scope = @event.registrations.where(checked_in_at: nil)
      scope = scope.where(category_id: @lineup.category.id) if @lineup.category
      count = scope.update_all(checked_in_at: Time.current, updated_at: Time.current)
      @lineup = Lineup.new(@event, params[:category])
      flash.now[:notice] = t("flash.registrations.checked_in_all", count: count)
      respond_to do |format|
        format.turbo_stream { render :table }
        format.html { redirect_to admin_event_path(@event, category: params[:category]), notice: flash.now[:notice] }
      end
    end

    def destroy
      @event.registrations.find(params[:id]).destroy
      redirect_to admin_event_path(@event, category: params[:category]), notice: t("flash.registrations.removed"), status: :see_other
    end

    private
      def set_event = @event = Event.find(params[:event_id])
      def set_lineup = @lineup = Lineup.new(@event, params[:category])

      def registration_params
        params.expect(registration: %i[rider_id category_id])
      end

      # Mit Turbo wird nur die Zeile samt Zählern ersetzt, sonst geht es zurück zur Aufstellung.
      def respond_with_row(registration, alert: nil)
        @registration = registration
        flash.now[:alert] = alert if alert
        respond_to do |format|
          format.turbo_stream { render :row }
          format.html do
            redirect_to admin_event_path(@event, category: params[:category]), alert: alert,
                        notice: (alert ? nil : t("flash.registrations.saved"))
          end
        end
      end
  end
end
