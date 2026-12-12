require "test_helper"

class Admin::InventoryItemsTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:staff)
    cookies[:locale] = "de"
    @event = events(:summer)
  end

  test "Inventar anlegen, ändern und löschen" do
    assert_difference "InventoryItem.count", 1 do
      post admin_inventory_items_path, params: { event_id: @event.id, inventory_item: { name: "Steigeisen", size: "42", quantity: 3, location: "Winterleiten" } }
    end
    assert_redirected_to admin_inventory_items_path(event_id: @event.id)
    item = InventoryItem.last
    patch admin_inventory_item_path(item), params: { inventory_item: { name: "Steigeisen", size: "42", quantity: 7 } }
    assert_equal 7, item.reload.quantity
    assert_difference "InventoryItem.count", -1 do
      delete admin_inventory_item_path(item)
    end
  end

  test "Ungültige Eingabe zeigt den Fehler" do
    post admin_inventory_items_path, params: { inventory_item: { name: "", quantity: 1 } }
    follow_redirect!
    assert_select "#alert", /Name/
  end

  test "Seite zeigt Abgleich mit dem Einsatzplan" do
    area = HelperArea.create!(name: "Rennen", position: 1)
    position = HelperPosition.create!(area: area, name: "Posten", starter_pack: "Funkgerät", position: 1)
    HelperAssignment.create!(event: @event, helper_position: position)
    InventoryItem.create!(name: "Funkgerät", quantity: 0)

    get admin_inventory_items_path(event_id: @event.id)
    assert_response :success
    assert_select "th", "Funkgerät"
    assert_select "td", /-1 · fehlt/
    assert_select "strong", /Bei einem Gegenstand reicht der Bestand nicht/
  end

  test "Ohne Recht für Helfer kein Zugriff" do
    sign_in_as users(:rider_user)
    get admin_inventory_items_path
    assert_response :forbidden
  end

  test "Einstellungen verlinken Positionen und Inventar" do
    get admin_settings_path
    assert_select "a[href=?]", admin_helper_positions_path
    assert_select "a[href=?]", admin_inventory_items_path
  end
end
