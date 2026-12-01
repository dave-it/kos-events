require "test_helper"

class AtsxSyncTest < ActiveSupport::TestCase
  FakeClient = Struct.new(:entries) do
    def registrations(_event_id) = entries
  end

  setup do
    @event = events(:summer)
    @event.update!(atsx_event_id: 237)
    @user = users(:staff)
    @user.update!(atsx_username: "race.admin", atsx_password: "geheim-pw")
  end

  def entry(overrides = {})
    { "firstname" => "EVA", "lastname" => "BEISPIEL", "category" => "Women", "code" => "ger0002f", "gender" => "F",
      "email" => "Eva@Example.com", "birthday" => "2001-05-04", "nation" => "GER", "bib" => 12,
      "hasSeasonLicense" => true, "paidEventLicense" => false, "paidRegistrationFee" => true,
      "worldChampionshipRank" => 5, "worldChampionshipPoints" => 210.0, "worldRankingRank" => 12, "worldRankingPoints" => 340 }.merge(overrides)
  end

  def sync(*entries) = AtsxSync.new(@event, @user, client: FakeClient.new(entries)).call

  test "legt Fahrer und Anmeldung neu an und übernimmt Lizenz, Gebühr, Ranglisten und Startnummer" do
    result = sync(entry)

    assert_equal [ 1, 0, 1, [] ], [ result.created, result.updated, result.riders_created, result.skipped ]
    rider = Rider.find_by!(email: "eva@example.com")
    assert_equal [ "Eva", "Beispiel", "GER", "GER0002F", true, Date.new(2001, 5, 4) ],
                 [ rider.firstname, rider.lastname, rider.nation, rider.atsx_code, rider.female?, rider.birthday ]
    assert_not rider.public_profile?, "Neue Fahrer sind nicht öffentlich"

    reg = @event.registrations.find_by!(rider: rider)
    assert_equal categories(:women), reg.category
    assert_equal [ 12, true, true, false ], [ reg.start_number, reg.fee_paid?, reg.atsx_season_license?, reg.atsx_event_license? ]
    assert_equal [ 5, 210, 12, 340 ], [ reg.wc_rank, reg.wc_points, reg.wr_rank, reg.wr_points ]
  end

  test "findet vorhandene Fahrer über E-Mail, Namen und ATSX-Code" do
    by_email = entry("firstname" => "Anna", "lastname" => "Fast", "email" => "ANNA@example.com", "code" => "AUT0007F", "bib" => 7)
    by_name = entry("firstname" => "ben", "lastname" => "SLOW", "email" => nil, "code" => "SUI0001M", "category" => "Pro Men", "bib" => 3)
    result = sync(by_email, by_name)

    assert_equal [ 1, 1, 0 ], [ result.created, result.updated, result.riders_created ]
    assert_equal "AUT0007F", riders(:anna).reload.atsx_code
    assert_equal "SUI0001M", riders(:ben).reload.atsx_code

    second = sync(by_name.merge("firstname" => "Ben", "email" => nil, "bib" => 4))
    assert_equal 4, @event.registrations.find_by!(rider: riders(:ben)).start_number, "ATSX-Startnummer wird übernommen"
    assert_equal [ 0, 1 ], [ second.created, second.updated ]
  end

  test "Fahrer mit gleichem Namen ohne E-Mail werden nicht geraten" do
    Rider.create!(firstname: "Ben", lastname: "Slow", email: "ben2@example.com")
    result = sync(entry("firstname" => "Ben", "lastname" => "Slow", "email" => nil, "code" => "SUI0001M"))

    assert_equal [ 0, 0 ], [ result.created, result.riders_created ]
    assert_equal [ AtsxSync::Skipped.new(name: "Ben Slow", reason: :no_email) ], result.skipped
  end

  test "setzt von Hand Abgehaktes nie zurück" do
    reg = registrations(:anna_summer)
    reg.update!(fee_paid: true, atsx_event_license: true)
    sync(entry("firstname" => "Anna", "lastname" => "Fast", "email" => "anna@example.com", "bib" => 7,
               "paidRegistrationFee" => false, "paidEventLicense" => false, "hasSeasonLicense" => false))
    reg.reload
    assert reg.fee_paid?
    assert reg.atsx_event_license?
  end

  test "übernimmt keine Startnummer, die in der Kategorie schon vergeben ist" do
    sync(entry("bib" => 7)) # Nummer 7 gehört in "Women" schon Anna
    assert_nil @event.registrations.find_by!(rider: Rider.find_by!(email: "eva@example.com")).start_number
    assert_equal 7, registrations(:anna_summer).reload.start_number
  end

  test "überspringt unbekannte Kategorien und Einträge ohne E-Mail, mit Grund" do
    result = sync(entry("category" => "Masters"), entry("email" => "", "code" => "XXX0001M", "lastname" => "OHNEMAIL"))
    assert_equal [ 0, 0 ], [ result.created, result.riders_created ]
    assert_equal [ :unknown_category, :no_email ], result.skipped.map(&:reason)
    assert_equal "Eva Ohnemail", result.skipped.last.name.then { |n| n.split.map(&:capitalize).join(" ") }
  end

  test "ist wiederholbar und löscht nichts" do
    sync(entry)
    again = sync(entry)
    assert_equal [ 0, 0, 0 ], [ again.created, again.updated, again.riders_created ]
    assert_equal 2, @event.registrations.count
    assert_equal 1, Rider.where(email: "eva@example.com").count
  end

  test "merkt sich den Zeitpunkt des Abgleichs" do
    assert_nil @event.atsx_synced_at
    sync(entry)
    assert_in_delta Time.current, @event.reload.atsx_synced_at, 5
  end

  test "ohne Zugang oder Event-ID" do
    @user.update!(atsx_password: nil)
    error = assert_raises(AtsxSync::NotConfigured) { sync(entry) }
    assert_equal :login, error.reason

    @user.update!(atsx_password: "x")
    @event.update!(atsx_event_id: nil)
    error = assert_raises(AtsxSync::NotConfigured) { sync(entry) }
    assert_equal :event, error.reason
  end
end
