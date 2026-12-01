module Admin
  # "ATSX-Daten aktualisieren": gleicht die Aufstellung eines Events mit den ATSX-Anmeldungen ab.
  class AtsxSyncsController < BaseController
    require_permission :lineup
    MAX_LISTED = 5

    def create
      event = Event.find(params[:event_id])
      result = AtsxSync.new(event, current_user).call
      redirect_to admin_event_path(event), notice: summary(result), alert: skipped_text(result)
    rescue AtsxSync::NotConfigured => e
      target = e.reason == :login ? admin_settings_path : edit_admin_event_path(event)
      redirect_to target, alert: t("flash.atsx.need_#{e.reason}")
    rescue AtsxClient::AuthenticationFailed
      redirect_to admin_settings_path, alert: t("flash.atsx.auth_failed")
    rescue AtsxClient::NotFound
      redirect_to edit_admin_event_path(event), alert: t("flash.atsx.not_found", id: event.atsx_event_id)
    rescue AtsxClient::Unreachable
      redirect_to admin_event_path(event), alert: t("flash.atsx.unreachable")
    rescue AtsxClient::Error
      redirect_to admin_event_path(event), alert: t("flash.atsx.error")
    end

    private
      def summary(result)
        t("flash.atsx.done", created: result.created, updated: result.updated, riders: result.riders_created, skipped: result.skipped.size)
      end

      # Übersprungene Einträge mit Grund (gekürzt, damit die Meldung ins Cookie passt).
      def skipped_text(result)
        return if result.skipped.empty?

        listed = result.skipped.first(MAX_LISTED).map { |s| "#{s.name} (#{t("flash.atsx.reasons.#{s.reason}")})" }
        rest = result.skipped.size - listed.size
        [ t("flash.atsx.skipped"), listed.join(", "), (t("flash.atsx.more", count: rest) if rest.positive?) ].compact.join(" ")
      end
  end
end
