require "test_helper"

class WaiversControllerTest < ActionDispatch::IntegrationTest
  setup do
    @event = events(:summer)
    @anna = riders(:anna)
    sign_in_as users(:rider_user)
    cookies[:locale] = "en"
  end

  def attach_template(name, fixture = "waiver.pdf")
    @event.public_send(name).attach(io: file_fixture(fixture).open, filename: "#{name}.pdf", content_type: "application/pdf")
  end

  def upload(fixture = "waiver.pdf", type = "application/pdf")
    post waiver_path(@event), params: { file: fixture_file_upload(fixture, type) }
  end

  test "Seite ohne veröffentlichte Vorlage" do
    get waiver_path(@event)
    assert_response :success
    assert_select "h2", "Waiver still missing"
    assert_select "p", /not been published for this race yet/
    assert_select "a[href=?]", waiver_template_path(@event), count: 0
  end

  test "Vorlage in der Sprache des Fahrers, sonst in der anderen" do
    attach_template :waiver_adult_de
    get waiver_template_path(@event)
    assert_response :success
    assert_equal "application/pdf", response.media_type, "Fallback auf Deutsch, solange es keine englische gibt"

    attach_template :waiver_adult_en
    @anna.update!(locale: "en")
    assert_equal @event.waiver_adult_en.blob, @event.waiver_template_for(@anna.registrations.to_a, @anna.locale).blob
    @anna.update!(locale: "de")
    assert_equal @event.waiver_adult_de.blob, @event.waiver_template_for(@anna.registrations.to_a, @anna.locale).blob
  end

  test "Junioren-Kategorie bekommt die Fassung für unter 18" do
    attach_template :waiver_adult_en
    attach_template :waiver_junior_en
    categories(:women).update!(juniors: true)
    @anna.update!(locale: "en")

    assert_equal @event.waiver_junior_en.blob, @event.waiver_template_for(@anna.registrations.includes(:category).to_a, "en").blob
    get waiver_path(@event)
    assert_select "a[href=?]", waiver_template_path(@event)
  end

  test "Hochladen legt einen wartenden Waiver an" do
    assert_difference "WaiverUpload.count", 1 do
      upload
    end
    assert_redirected_to waiver_path(@event)
    follow_redirect!
    assert_select "#notice", /uploaded/
    assert_select "h2", "Waiver is being checked"
    assert WaiverUpload.find_by!(rider: @anna, event: @event).pending?
  end

  test "Foto wird angenommen, ein zweiter Upload ersetzt den ersten" do
    upload("waiver.png", "image/png")
    upload
    assert_equal 1, WaiverUpload.where(rider: @anna).count
    assert_equal "application/pdf", WaiverUpload.find_by!(rider: @anna).file.content_type
  end

  test "falscher Dateityp und fehlende Datei" do
    assert_no_difference "WaiverUpload.count" do
      upload("not_a_waiver.txt", "text/plain")
      assert_redirected_to waiver_path(@event)
      assert_match "PDF or an image", flash[:alert]

      upload("fake.pdf", "application/pdf")
      assert_match "PDF or an image", flash[:alert]

      post waiver_path(@event)
      assert_match "choose a file", flash[:alert]
    end
  end

  test "ist der Waiver bestätigt, ist kein neuer Upload nötig" do
    registrations(:anna_summer).update!(waiver_signed_at: Time.current)
    get waiver_path(@event)
    assert_select "h2", "Waiver confirmed"
    assert_select "input[type=file]", count: 0

    assert_no_difference "WaiverUpload.count" do
      upload
    end
    assert_match "already confirmed", flash[:alert]
  end

  test "abgelehnter Waiver zeigt den Hinweis des Teams" do
    upload
    WaiverUpload.find_by!(rider: @anna).reject!(by: users(:staff), note: "Unterschrift fehlt")
    get waiver_path(@event)
    assert_select "h2", "Please upload your waiver again"
    assert_select "p", /Unterschrift fehlt/
  end

  test "eigene Datei ansehen" do
    upload
    get waiver_file_path(@event)
    assert_response :success
    assert_equal "application/pdf", response.media_type
    assert_match "inline", response.headers["Content-Disposition"]
  end

  test "Event ohne Anmeldung des Fahrers oder unveröffentlicht gibt es nicht" do
    get waiver_path(events(:draft))
    assert_response :not_found
    @event.registrations.where(rider: @anna).destroy_all
    get waiver_path(@event)
    assert_response :not_found
  end

  test "fremde Dateien sind nicht erreichbar" do
    other = Rider.create!(firstname: "Eva", lastname: "Fremd", email: "eva@example.com")
    other_reg = @event.registrations.create!(rider: other, category: categories(:pro), start_number: 5)
    WaiverUpload.new(rider: other, event: @event).tap { |u| u.file.attach(io: file_fixture("waiver.pdf").open, filename: "x.pdf", content_type: "application/pdf") }.save!

    get waiver_file_path(@event)
    assert_response :not_found
    assert other_reg.persisted?
  end

  test "Besucher, Helfer und Gäste haben keinen Zugriff" do
    sign_out
    get waiver_path(@event)
    assert_redirected_to new_session_path

    sign_in_as users(:visitor)
    get waiver_path(@event)
    assert_response :forbidden
  end

  test "Startseite und Profil verlinken auf den Waiver mit dem aktuellen Stand" do
    get hub_path
    assert_select "a[href=?]", waiver_path(@event), text: "Upload waiver"
    get profile_hub_path
    assert_select "a[href=?]", waiver_path(@event), text: "Upload waiver"

    upload
    get hub_path
    assert_select "a[href=?]", waiver_path(@event), text: "Waiver in review"
  end
end
