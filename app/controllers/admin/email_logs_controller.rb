module Admin
  # Mail-Protokoll: wann was an wen ging und ob der Mailserver es angenommen hat. Nur für Admins.
  class EmailLogsController < BaseController
    before_action :require_staff

    PER_PAGE = 200

    def index
      @q = params[:q].to_s.strip
      @only_failed = params[:status] == "failed"
      scope = EmailLog.search(@q)
      scope = scope.failed if @only_failed
      @total = scope.count
      @logs = scope.recent.limit(PER_PAGE)
      @failed_total = EmailLog.failed.count
    end
  end
end
