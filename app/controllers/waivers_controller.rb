# Verzichtserklärung (Waiver) für Fahrer: Vorlage herunterladen, unterschrieben hochladen, Stand sehen.
class WaiversController < ApplicationController
  include SendsFiles

  layout "app"
  before_action :require_rider
  before_action :set_event
  rate_limit to: 12, within: 1.hour, only: :create, with: -> { redirect_to waiver_path(params[:event_id]), alert: I18n.t("flash.try_again_later") }

  def show
    @template = @event.waiver_template_for(@registrations, @rider.locale)
    @upload = @event.waiver_uploads.find_by(rider: @rider)
    @state = WaiverStatus.for(@rider, @event, registrations: @registrations, upload: @upload)
  end

  def create
    state = WaiverStatus.for(@rider, @event, registrations: @registrations)
    return redirect_to waiver_path(@event), alert: t("flash.waivers.already_done") if state == :done

    file = params[:file]
    return redirect_to waiver_path(@event), alert: t("flash.waivers.no_file") unless file.respond_to?(:original_filename)

    upload = @event.waiver_uploads.find_or_initialize_by(rider: @rider)
    upload.replace_file(file)
    if upload.save
      redirect_to waiver_path(@event), notice: t("flash.waivers.uploaded")
    else
      redirect_to waiver_path(@event), alert: upload.errors.full_messages.to_sentence
    end
  end

  def template
    template = @event.waiver_template_for(@registrations, @rider.locale) or raise ActiveRecord::RecordNotFound
    send_attachment template, inline: true
  end

  # Die eigene hochgeladene Datei ansehen.
  def file
    upload = @event.waiver_uploads.find_by!(rider: @rider)
    send_attachment upload.file, inline: upload.inline?
  end

  private
    def set_event
      @rider = current_user.rider
      @event = Event.published.find(params[:event_id])
      @registrations = @rider.registrations.where(event_id: @event.id).includes(:category).to_a
      raise ActiveRecord::RecordNotFound if @registrations.empty?
    end
end
