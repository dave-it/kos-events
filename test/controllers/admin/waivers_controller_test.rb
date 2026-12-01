require "test_helper"

class Admin::WaiversControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:staff)
    cookies[:locale] = "en"
    @event = events(:summer)
    @anna_upload = make_upload(riders(:anna))
    @ben_upload = make_upload(riders(:ben), "waiver.png", "image/png")
    @event.registrations.create!(rider: riders(:ben), category: categories(:pro), start_number: 3)
  end

  def make_upload(rider, fixture = "waiver.pdf", type = "application/pdf")
    WaiverUpload.new(rider: rider, event: @event).tap do |upload|
      upload.file.attach(io: file_fixture(fixture).open, filename: fixture, content_type: type)
    end.tap(&:save!)
  end

  test "Liste zeigt wartende zuerst" do
    @ben_upload.confirm!(by: users(:staff))
    get admin_event_waivers_path(@event)
    assert_response :success
    names = css_select("tbody tr td:first-child").map(&:text)
    assert_equal [ "Anna Fast", "Ben Slow" ], names
  end

  test "Prüfseite zeigt PDF als Vorschau und Bild direkt" do
    get admin_event_waiver_path(@event, @anna_upload)
    assert_response :success
    assert_select "iframe[src=?]", file_admin_event_waiver_path(@event, @anna_upload)
    get admin_event_waiver_path(@event, @ben_upload)
    assert_select "img[src=?]", file_admin_event_waiver_path(@event, @ben_upload)
  end

  test "Datei ausliefern" do
    get file_admin_event_waiver_path(@event, @anna_upload)
    assert_response :success
    assert_equal "application/pdf", response.media_type
    assert_equal File.binread(file_fixture("waiver.pdf")), response.body
  end

  test "Bestätigen setzt den Haken und springt zum nächsten wartenden Waiver" do
    patch confirm_admin_event_waiver_path(@event, @anna_upload)
    assert_redirected_to admin_event_waiver_path(@event, @ben_upload)
    assert @anna_upload.reload.confirmed?
    assert registrations(:anna_summer).reload.waiver_signed?

    patch confirm_admin_event_waiver_path(@event, @ben_upload)
    assert_redirected_to admin_event_waivers_path(@event)
    follow_redirect!
    assert_select "#notice", /Waiver of Ben Slow confirmed/
  end

  test "Zurückschicken mit Hinweis" do
    patch reject_admin_event_waiver_path(@event, @anna_upload), params: { note: "  Unterschrift fehlt  " }
    assert @anna_upload.reload.rejected?
    assert_equal "Unterschrift fehlt", @anna_upload.note
    assert_not registrations(:anna_summer).reload.waiver_signed?
  end

  test "Aufstellung: gelber Prüfen-Knopf, Filter und Zähler" do
    get admin_event_path(@event)
    assert_select "tr#registration_#{registrations(:anna_summer).id}[data-waiver-review=true]"
    assert_select "a[href=?]", admin_event_waiver_path(@event, @anna_upload)
    assert_select "button[data-chip=waiver-review]", /2\s+Waiver to check/
    assert_select "a[href=?]", admin_event_waivers_path(@event), text: /Waivers\s*2/

    @anna_upload.confirm!(by: users(:staff))
    get admin_event_path(@event)
    assert_select "tr#registration_#{registrations(:anna_summer).id}[data-waiver-review=false]"
    assert_select "a[href=?]", admin_event_waiver_path(@event, @anna_upload), count: 1 # kleines Dokument-Symbol
  end

  test "Nur das Team sieht Waiver anderer" do
    sign_out
    sign_in_as users(:rider_user)
    get admin_event_waivers_path(@event)
    assert_response :forbidden
    get file_admin_event_waiver_path(@event, @anna_upload)
    assert_response :forbidden
    patch confirm_admin_event_waiver_path(@event, @anna_upload)
    assert_response :forbidden
    assert @anna_upload.reload.pending?
  end

  test "Vorlagen am Event hochladen und entfernen" do
    patch admin_event_path(@event), params: { event: {
      waiver_adult_de: fixture_file_upload("waiver.pdf", "application/pdf"),
      waiver_junior_en: fixture_file_upload("waiver.pdf", "application/pdf")
    } }
    assert_redirected_to admin_event_path(@event)
    @event.reload
    assert @event.waiver_adult_de.attached?
    assert @event.waiver_junior_en.attached?
    assert_not @event.waiver_adult_en.attached?

    get edit_admin_event_path(@event)
    assert_select "input[type=file][name='event[waiver_adult_de]']"
    assert_select "input[type=checkbox][name=remove_waiver_adult_de]"

    patch admin_event_path(@event), params: { remove_waiver_adult_de: "1" }
    assert_not @event.reload.waiver_adult_de.attached?
    assert @event.waiver_junior_en.attached?
  end

  test "Vorlagen müssen PDFs sein" do
    patch admin_event_path(@event), params: { event: { waiver_adult_en: fixture_file_upload("waiver.png", "image/png") } }
    assert_response :unprocessable_entity
    assert_select "div", /must be a PDF/
    assert_not @event.reload.waiver_adult_en.attached?
  end

  test "Event löschen entfernt die Waiver mit" do
    assert_difference "WaiverUpload.count", -2 do
      delete admin_event_path(@event)
    end
  end
end
