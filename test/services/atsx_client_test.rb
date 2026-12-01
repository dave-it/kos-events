require "test_helper"
require_relative "../test_helpers/fake_atsx_server"

class AtsxClientTest < ActiveSupport::TestCase
  ENTRY = { "firstname" => "Eva", "lastname" => "Beispiel", "category" => "Women", "code" => "GER0002F" }.freeze

  setup do
    @server = FakeAtsxServer.new(username: "race.admin", password: "geheim-pw", events: { 237 => [ ENTRY ], 300 => "kein json" })
  end

  teardown { @server.stop }

  def client(password: "geheim-pw", base_url: @server.base_url)
    AtsxClient.new(username: "race.admin", password: password, base_url: base_url)
  end

  test "meldet sich an und liefert die Anmeldungen" do
    assert_equal [ ENTRY ], client.registrations(237)
    assert_equal [ "POST /api/authenticate", "GET /api/events/237/registrations" ], @server.requests.map { |r| "#{r[:method]} #{r[:path]}" }
    assert_equal "Bearer #{FakeAtsxServer::TOKEN}", @server.requests.last[:authorization]
  end

  test "holt das Token nur einmal" do
    atsx = client
    atsx.registrations(237)
    atsx.registrations(237)
    assert_equal 1, @server.requests.count { |r| r[:path] == "/api/authenticate" }
  end

  test "falsches Passwort" do
    assert_raises(AtsxClient::AuthenticationFailed) { client(password: "falsch").registrations(237) }
  end

  test "unbekanntes Event" do
    assert_raises(AtsxClient::NotFound) { client.registrations(999) }
  end

  test "ungültige Antwort" do
    assert_raises(AtsxClient::Error) { client.registrations(300) }
  end

  test "Server nicht erreichbar" do
    dead = @server.base_url.sub(/:\d+/, ":1")
    assert_raises(AtsxClient::Unreachable) { client(base_url: dead).registrations(237) }
  end

  test "Event-ID muss eine Zahl sein" do
    assert_raises(ArgumentError) { client.registrations("../admin") }
  end
end
