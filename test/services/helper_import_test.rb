require "test_helper"

class HelperImportTest < ActiveSupport::TestCase
  DIR = Rails.root.join("test/fixtures/files/helpers")

  def open_fixture(name) = File.open(DIR.join(name), "r:UTF-8")

  test "Titel werden in Bereich, Ort, Name und Tag zerlegt" do
    assert_equal({ order: 6, area: "Rennen", section: "Haus", name: "K-OS Operator", day: "saturday" },
                 HelperImport.parse_title("6_Rennen_Haus_K-OS Operator_Samstag"))
    assert_equal({ order: 6, area: "Rennen", section: "Ziel", name: "Photofinishkamera", day: "friday" },
                 HelperImport.parse_title("6__Rennen_Ziel_Photofinishkamera_Freitag"))
    assert_equal({ order: 1, area: "Organisation", section: nil, name: "Koordination", day: nil },
                 HelperImport.parse_title("1_Organisiation_Koordination"))
    assert_equal({ order: 2, area: "Sicherheit", section: nil, name: "Notarzt", day: "friday" },
                 HelperImport.parse_title("2_Sicherheit_Notarzt_Freitag"))
  end

  test "Positionen: Bereiche, Beschreibung, Starterpaket, Ausrüstung, Tag und Treffzeit" do
    result = HelperImport.positions(open_fixture("positions.csv"))
    assert_equal [ 8, 0 ], [ result.created, result.updated ]

    assert_equal %w[Organiastion Organisation Sicherheit Training Rennen Stream].sort, HelperArea.pluck(:name).sort
    bergrettung = HelperPosition.find_by!(legacy_title: "2_Sicherheit_Bergrettung_Freitag")
    assert_equal [ "Sicherheit", "Bergrettung", "friday", "16:30" ], [ bergrettung.area.name, bergrettung.name, bergrettung.default_day, bergrettung.default_meeting_time ]
    assert_equal [ "Wärmer", "Funkgerät" ], bergrettung.starter_items
    assert_equal "Birgt Fahrer von Strecke", bergrettung.description

    ziel = HelperPosition.find_by!(legacy_title: "4_Training_Strecke_Streckenposten Ziel")
    assert_equal "Strecke", ziel.section
    assert_equal "09:05", ziel.default_meeting_time, "einstellige Stunde wird aufgefüllt"
    assert_equal [ "Schaufel", "Besen" ], ziel.equipment_items

    photo = HelperPosition.find_by!(legacy_title: "6__Rennen_Ziel_Photofinishkamera_Freitag")
    assert_equal [ "Tablet", "Ladekabel" ], photo.starter_items, "leere Zeilen entfallen"
    assert_equal "both", HelperPosition.find_by!(legacy_title: "7_Stream_Kommentator").default_day, "Tag aus der Spalte"
    assert_equal "saturday", HelperPosition.find_by!(legacy_title: "6_Rennen_Haus_K-OS Operator_Samstag").default_day
  end

  test "Positionen sind wiederholbar, ohne Namen von Personen zu speichern" do
    HelperImport.positions(open_fixture("positions.csv"))
    again = HelperImport.positions(open_fixture("positions.csv"))
    assert_equal [ 0, 8 ], [ again.created, again.updated ]
    assert_equal 8, HelperPosition.count
    assert_equal 0, HelperContact.count, "Ohne Event werden keine Personen angelegt"
    assert_equal 0, HelperAssignment.count
  end

  test "Positionen mit Event übernehmen auch die Besetzung, legen fehlende Kontakte an" do
    event = events(:summer)
    HelperImport.contacts(open_fixture("contacts.csv"))
    result = HelperImport.positions(open_fixture("positions.csv"), event: event)

    assert_equal 5, result.assignments # Max (2 Positionen), Erika (2), Neu Person
    max = HelperContact.find_by!(email: "max.muster@example.com")
    assert_equal 2, max.assignments.count
    assignment = max.assignments.joins(:helper_position).find_by!(helper_positions: { legacy_title: "2_Sicherheit_Bergrettung_Samstag" })
    assert_equal "saturday", assignment.day
    assert_equal Date.new(2024, 1, 20), assignment.meeting_at.to_date, "das Datum aus der Tabelle gilt"
    assert_equal "15:45", assignment.meeting_at.strftime("%H:%M")
    only_time = HelperPosition.find_by!(legacy_title: "7_Stream_Kommentator")
    assert_nil HelperAssignment.meeting_at(event, only_time), "ohne Treffzeit kein Zeitpunkt"
    assert HelperContact.exists?(first_name: "Neu", last_name: "Person")
    assert_equal 5, HelperImport.positions(open_fixture("positions.csv"), event: event).then { event.helper_assignments.count }, "keine Doppelten"
  end

  test "Kontakte: Stammdaten, Steigeisen, Kategorie, Prüfhinweis" do
    result = HelperImport.contacts(open_fixture("contacts.csv"))
    assert_equal [ 4, 0, 1 ], [ result.created, result.updated, result.skipped ], "die Zeile ohne jeden Namen wird übersprungen"

    max = HelperContact.find_by!(email: "max.muster@example.com")
    assert_equal [ "Max Muster", "Helfer", "+43 664 1111111", "no", "L" ], [ max.name, max.category, max.phone, max.own_crampons, max.crampon_size ]
    assert_equal "Fährt mit dem Auto", max.notes
    assert_not max.needs_review?

    erika = HelperContact.find_by!(email: "erika@example.com")
    assert_equal [ "yes", "43 - XL", true ], [ erika.own_crampons, erika.crampon_size, erika.needs_review? ]

    firm = HelperContact.find_by!(title: "Beispiel Verein")
    assert_equal [ "Beispiel Verein", "unknown", nil ], [ firm.name, firm.own_crampons, firm.email ]
  end

  test "Kontakte sind wiederholbar und werden über E-Mail oder Namen wiedergefunden" do
    HelperImport.contacts(open_fixture("contacts.csv"))
    count = HelperContact.count
    again = HelperImport.contacts(open_fixture("contacts.csv"))
    assert_equal [ 0, count ], [ again.created, again.updated ]
    assert_equal count, HelperContact.count
  end

  test "Anfrage und Verfügbarkeit gelten für das gewählte Event" do
    event = events(:summer)
    HelperImport.contacts(open_fixture("contacts.csv"), event: event)

    max = HelperContact.find_by!(email: "max.muster@example.com").participations.find_by!(event: event)
    assert_equal [ "accepted", "yes", "yes" ], [ max.request_status, max.friday_status, max.saturday_status ]
    erika = HelperContact.find_by!(email: "erika@example.com").participations.find_by!(event: event)
    assert_equal [ "contacted", nil, "maybe", "Über Max gefragt" ], [ erika.request_status, erika.friday_status, erika.saturday_status, erika.notes ]
    assert_equal 0, HelperParticipation.where(event: events(:draft)).count
  end

  test "Kontakte werden mit Konten verknüpft, deren E-Mail passt" do
    users(:rider_user).update!(email_address: "erika@example.com")
    HelperImport.contacts(open_fixture("contacts.csv"))
    assert_equal users(:rider_user), HelperContact.find_by!(email: "erika@example.com").user
    assert_nil HelperContact.find_by!(email: "max.muster@example.com").user
    assert_equal HelperContact.find_by!(email: "erika@example.com"), users(:rider_user).helper_contact
  end

  test "Ergebnis nennt nur Zähler" do
    text = HelperImport.contacts(open_fixture("contacts.csv")).to_s
    assert_match(/\d+ neu, \d+ aktualisiert, \d+ übersprungen/, text)
    assert_no_match(/Muster|example/, text)
  end
end
