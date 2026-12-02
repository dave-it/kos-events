require "test_helper"

class HelperContactsTest < ActionDispatch::IntegrationTest
  setup do
    cookies[:locale] = "en"
    @max = HelperContact.create!(first_name: "Max", last_name: "Muster", phone: "+43 664 1111111", email: "max@example.com", category: "Helfer",
                                 own_crampons: "no", crampon_size: "L", notes: "Fährt mit dem Auto", needs_review: true)
    @firm = HelperContact.create!(title: "Beispiel Verein", category: "Subunternehmer")
    @helper = users(:helper)
    @video = chat_rooms(:video)
  end

  def make_lead = @video.memberships.create!(user: @helper, lead: true)

  test "Admin sieht die komplette Liste samt Verwaltung" do
    sign_in_as users(:staff)
    get helper_contacts_path
    assert_response :success
    assert_select "tbody tr", 2
    assert_select "a[href=?]", "mailto:max@example.com"
    assert_select "a[href=?]", "tel:+436641111111"
    assert_select "td", /Fährt mit dem Auto/
    assert_select "span", "Please check"
    assert_select "th", "Crampons"
    assert_select "a[href=?]", new_helper_contact_path
    assert_includes css_select("header nav a").map(&:text), "Volunteers"
  end

  test "Teamleiter sehen nur ihren Bereich, ohne interne Angaben und ohne Verwaltung" do
    @video.update!(contact_category: "Helfer")
    make_lead
    sign_in_as @helper
    get helper_contacts_path
    assert_response :success
    assert_select "tbody tr", 1
    assert_select "body", { text: /Beispiel Verein/, count: 0 }
    assert_select "a[href=?]", "tel:+436641111111"
    assert_select "td", text: /Fährt mit dem Auto/, count: 0
    assert_select "span", text: "Please check", count: 0
    assert_select "th", text: "Crampons", count: 0
    assert_select "a[href=?]", new_helper_contact_path, count: 0
    assert_select "button", text: "Invite", count: 0

    get new_helper_contact_path
    assert_response :forbidden
    post helper_contacts_path, params: { helper_contact: { first_name: "Neu", last_name: "Mensch" } }
    assert_response :forbidden
    delete helper_contact_path(@max)
    assert_response :forbidden
    assert HelperContact.exists?(@max.id)
  end

  test "Helfer ohne Leitung, Fahrer und Besucher haben keinen Zugriff" do
    [ :helper, :rider_user, :visitor ].each do |name|
      sign_out
      sign_in_as users(name)
      get helper_contacts_path
      assert_response :forbidden, name.to_s
    end
    sign_out
    get helper_contacts_path
    assert_redirected_to new_session_path
  end

  test "Subadmin sieht die Liste nur mit dem Helfer-Recht" do
    sign_in_as users(:subadmin)
    get helper_contacts_path
    assert_response :forbidden
    users(:subadmin).update!(permissions: %w[helpers])
    get helper_contacts_path
    assert_response :success
    assert_select "a[href=?]", new_helper_contact_path
  end

  test "Suche und Kategorie" do
    sign_in_as users(:staff)
    get helper_contacts_path, params: { q: "muster" }
    assert_select "tbody tr", 1
    get helper_contacts_path, params: { category: "Subunternehmer" }
    assert_select "tbody tr", 1
    assert_select "tbody td", /Beispiel Verein/
    get helper_contacts_path, params: { q: "gibtsnicht" }
    assert_select "tbody tr", 0
  end

  test "Status zum Event nur für Admins" do
    event = events(:summer)
    HelperParticipation.create!(event: event, helper_contact: @max, request_status: "accepted", friday_status: "yes", saturday_status: "maybe")
    sign_in_as users(:staff)
    get helper_contacts_path, params: { event_id: event.id }
    row = css_select("tbody tr").find { |tr| tr.text.include?("Max Muster") }
    assert_match(/Confirmed/, row.text)
    assert_match(/Yes/, row.text)
    assert_match(/Maybe/, row.text)
  end

  test "Kontakt anlegen, ändern, löschen" do
    sign_in_as users(:staff)
    assert_difference "HelperContact.count", 1 do
      post helper_contacts_path, params: { helper_contact: { first_name: "Neu", last_name: "Mensch", email: "Neu@Example.com", phone: " +43  1 2 ", category: "Helfer" } }
    end
    contact = HelperContact.find_by!(first_name: "Neu")
    assert_equal [ "neu@example.com", "+43 1 2" ], [ contact.email, contact.phone ]

    patch helper_contact_path(contact), params: { helper_contact: { crampon_size: "XL", own_crampons: "yes" } }
    assert_equal [ "XL", "yes" ], [ contact.reload.crampon_size, contact.own_crampons ]

    assert_no_difference "HelperContact.count" do
      post helper_contacts_path, params: { helper_contact: { phone: "123" } }
    end
    assert_response :unprocessable_entity
    assert_select "div", /needs a name/

    assert_difference "HelperContact.count", -1 do
      delete helper_contact_path(contact)
    end
  end

  test "doppelte E-Mail wird abgelehnt, auch mit anderer Schreibweise" do
    sign_in_as users(:staff)
    assert_no_difference "HelperContact.count" do
      post helper_contacts_path, params: { helper_contact: { first_name: "Zwei", last_name: "Max", email: "MAX@example.com" } }
    end
    assert_response :unprocessable_entity
  end

  test "Einladen: Einladung und Mail, danach Verknüpfung mit dem Konto" do
    sign_in_as users(:staff)
    assert_difference "Invitation.count", 1 do
      post invite_helper_contact_path(@max)
    end
    invitation = Invitation.find_by!(email: "max@example.com")
    assert_equal [ "helper", "en" ], [ invitation.role, invitation.locale ]
    assert_redirected_to helper_contacts_path

    invitation.accept!(password: "password123", password_confirmation: "password123")
    assert_equal User.find_by!(email_address: "max@example.com"), @max.reload.user

    assert_no_difference "Invitation.count" do
      post invite_helper_contact_path(@max)
    end
    assert_match "already has an account", flash[:alert]
    assert_no_difference "Invitation.count" do
      post invite_helper_contact_path(@firm)
    end
    assert_match "no email", flash[:alert]
  end

  test "Aufbewahrung: Kontakte ohne Konto und ohne Einsatz in 24 Monaten werden gelöscht" do
    old_event = Event.create!(name: "Altes Rennen", starts_at: 3.years.ago)
    recent = Event.create!(name: "Letztes Rennen", starts_at: 6.months.ago)
    stale = HelperContact.create!(first_name: "Alt", last_name: "Kontakt", created_at: 3.years.ago)
    HelperParticipation.create!(event: old_event, helper_contact: stale)
    active = HelperContact.create!(first_name: "Aktiv", last_name: "Kontakt", created_at: 3.years.ago)
    HelperParticipation.create!(event: recent, helper_contact: active)
    with_account = HelperContact.create!(first_name: "Mit", last_name: "Konto", created_at: 3.years.ago, user: users(:rider_user))
    assigned = HelperContact.create!(first_name: "Besetzt", last_name: "Kontakt", created_at: 3.years.ago)
    HelperAssignment.create!(event: recent, helper_position: HelperPosition.create!(area: HelperArea.create!(name: "Test"), name: "Test"), helper_contact: assigned)
    fresh = HelperContact.create!(first_name: "Neu", last_name: "Eingetragen")

    DataRetentionJob.perform_now

    assert_not HelperContact.exists?(stale.id)
    [ active, with_account, assigned, fresh, @max ].each { |contact| assert HelperContact.exists?(contact.id), contact.name }
  end

  test "Startseite der Teamleiter verweist auf die Kontakte" do
    make_lead
    sign_in_as @helper
    get guest_path
    assert_select "a[href=?]", helper_contacts_path
    sign_out
    sign_in_as User.create!(email_address: "helfer9@example.com", password: "password123", role: "helper")
    get guest_path
    assert_select "a[href=?]", helper_contacts_path, count: 0
  end
end
