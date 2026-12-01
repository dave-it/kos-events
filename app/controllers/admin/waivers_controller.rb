module Admin
  # Hochgeladene Waiver eines Events prüfen: ansehen, bestätigen oder zurückweisen.
  class WaiversController < BaseController
    require_permission :waivers
    include SendsFiles

    before_action :set_event
    before_action :set_upload, only: %i[show file confirm reject]

    def index
      order = Arel.sql("CASE waiver_uploads.status WHEN 'pending' THEN 0 WHEN 'rejected' THEN 1 ELSE 2 END, waiver_uploads.created_at")
      @uploads = @event.waiver_uploads.includes(:rider, :reviewed_by).with_attached_file.order(order)
    end

    def show
      @registrations = @event.registrations.where(rider_id: @upload.rider_id).includes(:category)
    end

    def file
      send_attachment @upload.file, inline: @upload.inline?
    end

    def confirm
      @upload.confirm!(by: current_user)
      redirect_to next_target, notice: t("flash.waivers.confirmed", name: @upload.rider.name)
    end

    def reject
      @upload.reject!(by: current_user, note: params[:note].to_s.strip.first(500))
      redirect_to next_target, notice: t("flash.waivers.rejected", name: @upload.rider.name)
    end

    private
      def set_event = @event = Event.find(params[:event_id])
      def set_upload = @upload = @event.waiver_uploads.find(params[:id])

      # Nach dem Prüfen gleich zum nächsten wartenden Waiver, sonst zur Liste.
      def next_target
        following = @event.waiver_uploads.pending.where.not(id: @upload.id).order(:created_at).first
        following ? admin_event_waiver_path(@event, following) : admin_event_waivers_path(@event)
      end
  end
end
