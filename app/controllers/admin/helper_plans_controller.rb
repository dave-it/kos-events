module Admin
  # Einsatzplan eines Events: welche Position wer an welchem Tag, wann und wo besetzt.
  class HelperPlansController < BaseController
    require_permission :helpers
    before_action :set_event

    def show
      @plan = HelperPlan.new(@event)
    end

    # Legt für jede aktive Position, die dem Event fehlt, eine freie Zeile aus der Vorlage an.
    def generate
      created = HelperAssignment.generate_for(@event)
      redirect_to admin_event_helper_plan_path(@event), notice: t("flash.helper_plan.generated", count: created.size)
    end

    private
      def set_event = @event = Event.find(params[:event_id])
  end
end
