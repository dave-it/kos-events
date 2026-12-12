require "test_helper"

class InventoryCheckTest < ActiveSupport::TestCase
  setup do
    @event = events(:summer)
    area = HelperArea.create!(name: "Rennen", position: 1)
    @post = HelperPosition.create!(area: area, name: "Streckenposten", starter_pack: "Steigeisen\nFunkgerät", equipment: "2 x Schaufel,\nBesen", position: 1)
    @goal = HelperPosition.create!(area: area, name: "Ziel", starter_pack: "Steigeisen\nWärmer", position: 2)
    @own = HelperContact.create!(first_name: "Eva", last_name: "Eigen", own_crampons: "yes")
    @sized = HelperContact.create!(first_name: "Sam", last_name: "Size", own_crampons: "no", crampon_size: "42")
    @blank = HelperContact.create!(first_name: "Bo", last_name: "Blank", own_crampons: "unknown")
    @a1 = HelperAssignment.create!(event: @event, helper_position: @post, helper_contact: @own)
    @a2 = HelperAssignment.create!(event: @event, helper_position: @post, helper_contact: @sized)
    @a3 = HelperAssignment.create!(event: @event, helper_position: @goal, helper_contact: @blank)
    @a4 = HelperAssignment.create!(event: @event, helper_position: @goal)
  end

  test "Position zählt Gegenstände, Mengen wie 2 x und Kommas am Zeilenende" do
    assert_equal({ "Steigeisen" => 1, "Funkgerät" => 1, "Schaufel" => 2, "Besen" => 1 }, @post.needs)
  end

  test "Bedarf ohne eigene Steigeisen, Abgleich mit dem Bestand nach Namen" do
    InventoryItem.create!(name: "Steigeisen", size: "42", quantity: 1)
    InventoryItem.create!(name: "Steigeisen", size: "44", quantity: 5)
    InventoryItem.create!(name: "funkgerät", quantity: 1)

    check = InventoryCheck.new(@event)
    crampons = check.rows.find { |row| row.name == "Steigeisen" }
    assert_equal [ 6, 3 ], [ crampons.stock, crampons.need ] # eigene Steigeisen (Eva) zählen nicht
    radio = check.rows.find { |row| row.name == "funkgerät" }
    assert_equal [ 1, 2 ], [ radio.stock, radio.need ]
    assert radio.short?
    assert_equal 1, check.short_count
  end

  test "Steigeisen nach Größe: bekannte Größe, unbekannte Größe und unbesetzte Position" do
    InventoryItem.create!(name: "Steigeisen", size: "42", quantity: 1)
    InventoryItem.create!(name: "Steigeisen", size: "44", quantity: 5)
    sizes = InventoryCheck.new(@event).rows.find { |row| row.name == "Steigeisen" }.sizes

    assert_equal [ [ "42", 1, 1 ], [ "44", 5, 0 ] ], sizes.select { |s| s.kind == :size }.map { |s| [ s.label, s.stock, s.need ] }
    assert_equal 1, sizes.find { |s| s.kind == :unknown }.need
    assert_equal 1, sizes.find { |s| s.kind == :open }.need
  end

  test "Gegenstände ohne Inventar werden aufgelistet" do
    InventoryItem.create!(name: "Steigeisen", quantity: 9)
    names = InventoryCheck.new(@event).unmatched.map(&:first)
    assert_includes names, "Schaufel"
    assert_includes names, "Wärmer"
    assert_not_includes names, "Steigeisen"
    assert_equal [ "Schaufel", 4 ], InventoryCheck.new(@event).unmatched.first
  end

  test "Inventar: Name Pflicht, Stückzahl nicht negativ, Größe je Name einmalig" do
    assert_not InventoryItem.new(name: "", quantity: 1).valid?
    assert_not InventoryItem.new(name: "Weste", quantity: -1).valid?
    InventoryItem.create!(name: "Steigeisen", size: "42", quantity: 1)
    assert_not InventoryItem.new(name: "steigeisen", size: "42", quantity: 2).valid?
    assert InventoryItem.new(name: "Steigeisen", size: "43", quantity: 2).valid?
  end
end
