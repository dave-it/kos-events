module Admin
  class QualificationSheetsController < BaseController
    require_permission :lineup

    def show
      event = Event.find(params[:event_id])
      sheet = QualificationSheet.new(event)
      send_data sheet.render, type: "application/pdf", disposition: "attachment", filename: sheet.filename
    end
  end
end
