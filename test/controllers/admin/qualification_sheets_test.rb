require "test_helper"

class Admin::QualificationSheetsTest < ActionDispatch::IntegrationTest
  setup do
    @event = events(:summer)
    @reg = registrations(:anna_summer)
  end

  test "Admin lädt die Qualifikations-PDF herunter" do
    @reg.update!(qualification_times: [ 31_200, 30_540 ])
    sign_in_as users(:staff)
    get admin_event_qualification_sheet_path(@event)

    assert_response :success
    assert_equal "application/pdf", response.media_type
    assert_match "attachment", response.headers["Content-Disposition"]
    assert_equal "%PDF", response.body[0, 4]
  end

  test "Fahrer ohne Zeit entfallen, Reihung nach Regel 305 mit Zeitformat" do
    @reg.update!(qualification_times: [ 31_200, 30_540 ])
    other = @event.registrations.create!(category: @reg.category, rider: riders(:ben), qualification_times: [ 30_540, 30_900 ])
    rows = QualificationSheet.new(@event).rows_for(@reg.category.reload)

    assert_equal [ other.rider.lastname, @reg.rider.lastname ], rows.map(&:last).first(2)
    assert_equal [ 1, 2 ], rows.map(&:rank).first(2)
    assert_equal "30.54", QualificationSheet.format_time(30_540)
    assert_equal "1:02.05", QualificationSheet.format_time(62_050)
  end

  test "Sonderzeichen in Namen lassen die PDF nicht abstürzen" do
    @reg.rider.update_columns(lastname: "Černý Łukasz Ωmega")
    @reg.update!(qualification_times: [ 30_000 ])
    sign_in_as users(:staff)
    get admin_event_qualification_sheet_path(@event)
    assert_response :success
  end

  test "ohne Berechtigung kein Zugriff" do
    sign_in_as users(:rider_user)
    get admin_event_qualification_sheet_path(@event)
    assert_not_equal 200, response.status
  end
end
