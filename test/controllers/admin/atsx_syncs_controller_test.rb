require "test_helper"
require_relative "../../test_helpers/fake_atsx_server"

class Admin::AtsxSyncsControllerTest < ActionDispatch::IntegrationTest
  ENTRIES = [
    { "firstname" => "Eva", "lastname" => "Beispiel", "category" => "Women", "code" => "GER0002F", "email" => "eva@example.com",
      "gender" => "F", "hasSeasonLicense" => true, "paidRegistrationFee" => true, "bib" => 12 },
    { "firstname" => "Max", "lastname" => "Master", "category" => "Masters", "code" => "AUT0003M", "email" => "max@example.com" }
  ].freeze

  setup do
    sign_in_as users(:staff)
    cookies[:locale] = "en"
    @event = events(:summer)
    @event.update!(atsx_event_id: 237)
    users(:staff).update!(atsx_username: "race.admin", atsx_password: "geheim-pw")
    @server = FakeAtsxServer.new(username: "race.admin", password: "geheim-pw", events: { 237 => ENTRIES })
    Rails.configuration.x.atsx_base_url = @server.base_url
  end

  teardown do
    Rails.configuration.x.atsx_base_url = nil
    @server.stop
  end

  test "Abgleich legt Anmeldungen an und meldet das Ergebnis samt übersprungenen Einträgen" do
    assert_difference [ "Registration.count", "Rider.count" ], 1 do
      post admin_event_atsx_sync_path(@event)
    end
    assert_redirected_to admin_event_path(@event)
    follow_redirect!
    assert_select "#notice", /1 new registrations, 0 updated, 1 new riders, 1 skipped/
    assert_select "#alert", /Max Master \(category not in this event\)/
    assert_select "tr", /Eva\s+Beispiel/
    assert_select "span", /synced/
  end

  test "Knopf ist auf der Aufstellung vorhanden" do
    get admin_event_path(@event)
    assert_select "form[action=?] button[title]", admin_event_atsx_sync_path(@event)
  end

  test "ohne ATSX-Zugang geht es zu den Einstellungen" do
    users(:staff).update!(atsx_password: nil)
    post admin_event_atsx_sync_path(@event)
    assert_redirected_to admin_settings_path
    assert_match "ATSX username and password", flash[:alert]
    assert_empty @server.requests
  end

  test "ohne ATSX-Event-ID geht es zum Event-Formular" do
    @event.update!(atsx_event_id: nil)
    post admin_event_atsx_sync_path(@event)
    assert_redirected_to edit_admin_event_path(@event)
  end

  test "falsches Passwort" do
    users(:staff).update!(atsx_password: "falsch")
    post admin_event_atsx_sync_path(@event)
    assert_redirected_to admin_settings_path
    assert_match "rejected the login", flash[:alert]
    assert_equal 0, Registration.where(event: @event).where.not(id: registrations(:anna_summer).id).count
  end

  test "unbekannte Event-ID" do
    @event.update!(atsx_event_id: 999)
    post admin_event_atsx_sync_path(@event)
    assert_redirected_to edit_admin_event_path(@event)
    assert_match "does not know event 999", flash[:alert]
  end

  test "ATSX nicht erreichbar" do
    Rails.configuration.x.atsx_base_url = @server.base_url.sub(/:\d+/, ":1")
    post admin_event_atsx_sync_path(@event)
    assert_redirected_to admin_event_path(@event)
    assert_match "could not be reached", flash[:alert]
  end

  test "Nur das Team darf abgleichen" do
    sign_out
    sign_in_as users(:rider_user)
    post admin_event_atsx_sync_path(@event)
    assert_response :forbidden
    assert_empty @server.requests
  end
end
