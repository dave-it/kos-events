module Admin
  class HelperAssignmentsController < BaseController
    require_permission :helpers
    before_action :set_event

    def create
      position = HelperPosition.active.find(params.expect(helper_assignment: [ :helper_position_id ])[:helper_position_id])
      assignment = @event.helper_assignments.create!(helper_position: position, day: position.default_day,
                                                     meeting_at: HelperAssignment.meeting_at(@event, position))
      redirect_to admin_event_helper_plan_path(@event, anchor: ActionView::RecordIdentifier.dom_id(assignment)), notice: t("flash.helper_plan.added", name: position.title)
    end

    # Person, Tag, Treffzeit, Treffpunkt und Notiz einer Position ändern (ohne Neuladen der Seite).
    def update
      @assignment = @event.helper_assignments.find(params[:id])
      if @assignment.update(assignment_params)
        respond_with_row
      else
        respond_with_row alert: @assignment.errors.full_messages.to_sentence
      end
    end

    def destroy
      @event.helper_assignments.find(params[:id]).destroy!
      redirect_to admin_event_helper_plan_path(@event), notice: t("flash.helper_plan.removed"), status: :see_other
    end

    private
      def set_event = @event = Event.find(params[:event_id])

      def assignment_params
        permitted = params.expect(helper_assignment: %i[helper_contact_id day meeting_at meeting_point notes])
        permitted[:helper_contact_id] = nil if permitted[:helper_contact_id].blank?
        permitted[:day] = nil if permitted[:day].blank?
        permitted
      end

      def respond_with_row(alert: nil)
        @assignment.reload
        @plan = HelperPlan.new(@event)
        flash.now[:alert] = alert if alert
        respond_to do |format|
          format.turbo_stream { render :update }
          format.html { redirect_to admin_event_helper_plan_path(@event), alert: alert }
        end
      end
  end
end
