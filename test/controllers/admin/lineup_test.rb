require "test_helper"

class Admin::LineupTest < ActionDispatch::IntegrationTest
  TURBO = { "Accept" => "text/vnd.turbo-stream.html" }.freeze

  setup do
    sign_in_as users(:staff)
    cookies[:locale] = "en"
    @event = events(:summer)
    @anna = registrations(:anna_summer)
    @ben = @event.registrations.create!(rider: riders(:ben), category: categories(:pro), start_number: 3)
  end

  test "Seite zeigt Kategorien mit Zahlen, Zeilen und Schnellfilter" do
    get admin_event_path(@event)
    assert_response :success
    assert_select "nav[aria-label=?] a", "Categories", /All\s+2/
    assert_select "nav a", /Pro Men\s+1/
    assert_select "tr#registration_#{@ben.id}", /Ben\s+Slow/
    assert_select "tr#registration_#{@anna.id}"
    assert_select "button[data-chip=no-fee]", /Fee missing/
  end

  test "Kategorie begrenzt die Tabelle" do
    get admin_event_path(@event, category: categories(:women).id)
    assert_select "tr#registration_#{@anna.id}"
    assert_select "tr#registration_#{@ben.id}", count: 0
  end

  test "Zeilen sind nach Startnummer sortiert, ohne Nummer zuletzt" do
    @anna.update!(start_number: nil)
    assert_equal [ @ben, @anna ], Lineup.new(@event).registrations, "erst Kategorie (Pro Men vor Women), dann Nummer"

    other = @event.registrations.create!(rider: riders(:anna), category: categories(:pro), start_number: 1)
    assert_equal [ other, @ben ], Lineup.new(@event, categories(:pro).id).registrations
  end

  test "Zähler" do
    @ben.update!(checked_in_at: Time.current, fee_paid: true, atsx_season_license: true)
    stats = Lineup.new(@event).stats
    assert_equal [ 2, 1, 1, 1, 0, 1 ], [ stats.total, stats.checked_in, stats.pending, stats.fee_paid, stats.waiver, stats.licensed ]
  end

  test "CSV-Export" do
    @ben.update!(fee_paid: true, atsx_event_license: true)
    riders(:ben).update!(nation: "SUI", atsx_code: "SUI0001M")
    get admin_event_path(@event, format: :csv)
    assert_response :success
    assert_equal "text/csv", response.media_type
    rows = CSV.parse(response.body, headers: true)
    ben = rows.find { |r| r["lastname"] == "Slow" }
    assert_equal [ "Pro Men", "3", "SUI", "SUI0001M", "yes", "event" ], ben.values_at("category", "number", "nation", "atsx_code", "fee_paid", "licence")
    assert_equal 2, rows.size
  end

  test "Gebühr, Verzicht und Check-in per Klick (Turbo Stream ersetzt Zeile und Zähler)" do
    patch toggle_admin_event_registration_path(@event, @ben, field: "fee"), headers: TURBO
    assert_response :success
    assert_match "turbo-stream", response.body
    assert_match "registration_#{@ben.id}", response.body
    assert_match "lineup_stats", response.body
    assert @ben.reload.fee_paid?

    patch toggle_admin_event_registration_path(@event, @ben, field: "waiver"), headers: TURBO
    assert @ben.reload.waiver_signed?
    patch toggle_admin_event_registration_path(@event, @ben, field: "checked_in"), headers: TURBO
    assert @ben.reload.checked_in?
    patch toggle_admin_event_registration_path(@event, @ben, field: "fee"), headers: TURBO
    assert_not @ben.reload.fee_paid?
  end

  test "Event-Lizenz lässt sich umschalten, Saisonlizenz nicht" do
    patch toggle_admin_event_registration_path(@event, @ben, field: "license"), headers: TURBO
    assert @ben.reload.atsx_event_license?

    @anna.update!(atsx_season_license: true)
    patch toggle_admin_event_registration_path(@event, @anna, field: "license"), headers: TURBO
    assert_response :success
    assert_match "cannot be changed", response.body
    assert_not @anna.reload.atsx_event_license?
  end

  test "Unbekanntes Feld wird abgelehnt" do
    patch toggle_admin_event_registration_path(@event, @ben, field: "points")
    assert_response :unprocessable_entity
  end

  test "Umschalten ohne Turbo leitet zur Aufstellung zurück" do
    patch toggle_admin_event_registration_path(@event, @ben, field: "fee", category: categories(:pro).id)
    assert_redirected_to admin_event_path(@event, category: categories(:pro).id)
  end

  test "Startnummer per Turbo ändern, doppelte Nummer zeigt eine Meldung und behält die alte" do
    patch admin_event_registration_path(@event, @ben), params: { registration: { start_number: 11 } }, headers: TURBO
    assert_equal 11, @ben.reload.start_number

    @event.registrations.create!(rider: riders(:anna), category: categories(:pro), start_number: 20)
    patch admin_event_registration_path(@event, @ben), params: { registration: { start_number: 20 } }, headers: TURBO
    assert_response :success
    assert_match "role=\"alert\"", response.body
    assert_equal 11, @ben.reload.start_number
  end

  test "Alle einchecken gilt nur für die gewählte Kategorie" do
    post check_in_all_admin_event_registrations_path(@event, category: categories(:pro).id), headers: TURBO
    assert_response :success
    assert_match "1 rider checked in", response.body
    assert @ben.reload.checked_in?
    assert_not @anna.reload.checked_in?
  end

  test "Alle einchecken ohne Kategorie betrifft das ganze Event und schont bereits Eingecheckte" do
    earlier = 2.hours.ago.change(usec: 0)
    @anna.update!(checked_in_at: earlier)
    post check_in_all_admin_event_registrations_path(@event), headers: TURBO
    assert @ben.reload.checked_in?
    assert_equal earlier, @anna.reload.checked_in_at
  end

  test "Nur das Team darf die Aufstellung ändern" do
    sign_out
    sign_in_as users(:rider_user)
    patch toggle_admin_event_registration_path(@event, @ben, field: "fee"), headers: TURBO
    assert_response :forbidden
    post check_in_all_admin_event_registrations_path(@event)
    assert_response :forbidden
    assert_not @ben.reload.fee_paid?
  end

  test "Event-Formular speichert die ATSX-Event-ID" do
    patch admin_event_path(@event), params: { event: { atsx_event_id: 237 } }
    assert_equal 237, @event.reload.atsx_event_id
    get admin_event_path(@event)
    assert_select "p", /ATSX event 237/
  end
end
