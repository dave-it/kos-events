require "test_helper"

class WaiverUploadTest < ActiveSupport::TestCase
  setup do
    @event = events(:summer)
    @rider = riders(:anna)
  end

  def build(fixture = "waiver.pdf", type = "application/pdf")
    upload = WaiverUpload.new(rider: @rider, event: @event)
    upload.file.attach(io: file_fixture(fixture).open, filename: fixture, content_type: type)
    upload
  end

  test "PDF und Bild werden angenommen" do
    assert build.valid?
    assert build("waiver.png", "image/png").valid?
  end

  test "ohne Datei ungültig" do
    assert_not WaiverUpload.new(rider: @rider, event: @event).valid?
  end

  test "falscher Dateityp wird abgelehnt, auch wenn der Name nach PDF aussieht" do
    assert_not build("not_a_waiver.txt", "text/plain").valid?
    fake = build("fake.pdf", "application/pdf")
    assert_not fake.valid?, "Der Inhalt zählt, nicht die Endung"
    assert_includes fake.errors.full_messages.to_sentence, "PDF"
  end

  test "zu große Datei wird abgelehnt" do
    upload = build
    upload.file.blob.byte_size = WaiverUpload::MAX_SIZE + 1
    assert_not upload.valid?
    assert upload.errors.of_kind?(:file, :too_large)
  end

  test "bestätigen setzt den Waiver aller Anmeldungen des Fahrers im Event" do
    upload = build.tap(&:save!)
    other = @event.registrations.create!(rider: @rider, category: categories(:pro), start_number: 2)

    upload.confirm!(by: users(:staff))

    assert upload.reload.confirmed?
    assert_equal users(:staff), upload.reviewed_by
    assert registrations(:anna_summer).reload.waiver_signed?
    assert other.reload.waiver_signed?
  end

  test "zurückschicken nimmt den Waiver zurück und speichert den Hinweis" do
    upload = build.tap(&:save!)
    upload.confirm!(by: users(:staff))
    upload.reject!(by: users(:staff), note: "Unterschrift fehlt")

    assert upload.reload.rejected?
    assert_equal "Unterschrift fehlt", upload.note
    assert_not registrations(:anna_summer).reload.waiver_signed?
  end

  test "neue Datei setzt den Status zurück" do
    upload = build.tap(&:save!)
    upload.reject!(by: users(:staff), note: "unleserlich")
    upload.replace_file(io: file_fixture("waiver.png").open, filename: "waiver.png", content_type: "image/png")
    upload.save!

    assert upload.reload.pending?
    assert_nil upload.note
    assert_nil upload.reviewed_by
    assert_equal "image/png", upload.file.content_type
  end

  test "pro Fahrer und Event nur ein Waiver" do
    build.save!
    assert_raises(ActiveRecord::RecordNotUnique) { build.save!(validate: false) }
  end

  test "WaiverStatus" do
    reg = registrations(:anna_summer)
    assert_equal :open, WaiverStatus.for(@rider, @event)

    upload = build.tap(&:save!)
    assert_equal :review, WaiverStatus.for(@rider, @event)

    upload.reject!(by: users(:staff))
    assert_equal :rejected, WaiverStatus.for(@rider, @event)

    reg.update!(waiver_signed_at: Time.current)
    assert_equal :done, WaiverStatus.for(@rider, @event)
  end
end
