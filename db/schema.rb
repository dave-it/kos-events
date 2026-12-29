# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_29_140000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "categories", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.boolean "female", default: false, null: false
    t.boolean "juniors", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "legacy_id"
    t.index ["event_id", "name"], name: "index_categories_on_event_id_and_name", unique: true
    t.index ["event_id"], name: "index_categories_on_event_id"
    t.index ["legacy_id"], name: "index_categories_on_legacy_id", unique: true, where: "(legacy_id IS NOT NULL)"
  end

  create_table "chat_memberships", force: :cascade do |t|
    t.bigint "chat_room_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "lead", default: false, null: false
    t.index ["chat_room_id", "user_id"], name: "index_chat_memberships_on_chat_room_id_and_user_id", unique: true
    t.index ["chat_room_id"], name: "index_chat_memberships_on_chat_room_id"
    t.index ["user_id"], name: "index_chat_memberships_on_user_id"
  end

  create_table "chat_messages", force: :cascade do |t|
    t.bigint "chat_room_id", null: false
    t.bigint "user_id"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chat_room_id", "id"], name: "index_chat_messages_on_chat_room_id_and_id"
    t.index ["user_id"], name: "index_chat_messages_on_user_id"
  end

  create_table "chat_reads", force: :cascade do |t|
    t.bigint "chat_room_id", null: false
    t.bigint "user_id", null: false
    t.bigint "last_read_message_id", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "emailed_at"
    t.index ["chat_room_id", "user_id"], name: "index_chat_reads_on_chat_room_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_chat_reads_on_user_id"
  end

  create_table "chat_rooms", force: :cascade do |t|
    t.string "name_de", null: false
    t.string "name_en", null: false
    t.string "description_de"
    t.string "description_en"
    t.string "audience", default: [], null: false, array: true
    t.boolean "organizers_only", default: false, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "restricted", default: false, null: false
    t.string "contact_category"
    t.index ["name_de"], name: "index_chat_rooms_on_name_de", unique: true
  end

  create_table "contact_distinct_pairs", force: :cascade do |t|
    t.bigint "first_id", null: false
    t.bigint "second_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["first_id", "second_id"], name: "index_contact_distinct_pairs_on_first_id_and_second_id", unique: true
    t.index ["first_id"], name: "index_contact_distinct_pairs_on_first_id"
    t.index ["second_id"], name: "index_contact_distinct_pairs_on_second_id"
  end

  create_table "contacts", force: :cascade do |t|
    t.string "first_name"
    t.string "last_name"
    t.string "title"
    t.string "email"
    t.string "phone"
    t.text "note"
    t.bigint "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((email)::text)", name: "index_contacts_on_lower_email", unique: true, where: "(email IS NOT NULL)"
    t.index ["user_id"], name: "index_contacts_on_user_id", unique: true
  end

  create_table "email_logs", force: :cascade do |t|
    t.string "recipient", null: false
    t.string "subject"
    t.string "kind", null: false
    t.string "status", default: "sent", null: false
    t.string "error"
    t.string "message_id"
    t.datetime "created_at", null: false
    t.index ["created_at"], name: "index_email_logs_on_created_at"
    t.index ["recipient"], name: "index_email_logs_on_recipient"
  end

  create_table "events", force: :cascade do |t|
    t.string "name", null: false
    t.string "location"
    t.text "description"
    t.datetime "starts_at", null: false
    t.datetime "ends_at"
    t.boolean "published", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "legacy_id"
    t.text "info_de"
    t.text "info_en"
    t.string "registration_url"
    t.datetime "registration_deadline"
    t.integer "atsx_event_id"
    t.datetime "atsx_synced_at"
    t.index ["legacy_id"], name: "index_events_on_legacy_id", unique: true, where: "(legacy_id IS NOT NULL)"
    t.index ["published"], name: "index_events_on_published"
    t.index ["starts_at"], name: "index_events_on_starts_at"
  end

  create_table "heat_entries", force: :cascade do |t|
    t.bigint "heat_id", null: false
    t.bigint "registration_id", null: false
    t.integer "place"
    t.integer "gate_pick"
    t.string "gate_color"
    t.integer "legacy_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["heat_id", "registration_id"], name: "index_heat_entries_on_heat_id_and_registration_id", unique: true
    t.index ["heat_id"], name: "index_heat_entries_on_heat_id"
    t.index ["legacy_id"], name: "index_heat_entries_on_legacy_id", unique: true, where: "(legacy_id IS NOT NULL)"
    t.index ["registration_id"], name: "index_heat_entries_on_registration_id"
  end

  create_table "heats", force: :cascade do |t|
    t.bigint "category_id", null: false
    t.integer "round", default: 0, null: false
    t.integer "number", default: 1, null: false
    t.boolean "lcq", default: false, null: false
    t.boolean "finished", default: false, null: false
    t.integer "legacy_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category_id", "round", "number", "lcq"], name: "index_heats_on_category_id_and_round_and_number_and_lcq"
    t.index ["category_id"], name: "index_heats_on_category_id"
    t.index ["legacy_id"], name: "index_heats_on_legacy_id", unique: true, where: "(legacy_id IS NOT NULL)"
  end

  create_table "helper_areas", force: :cascade do |t|
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_helper_areas_on_name", unique: true
  end

  create_table "helper_assignments", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "helper_position_id", null: false
    t.bigint "helper_contact_id"
    t.string "day"
    t.datetime "meeting_at"
    t.string "meeting_point"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id", "helper_position_id"], name: "index_helper_assignments_on_event_id_and_helper_position_id"
    t.index ["event_id"], name: "index_helper_assignments_on_event_id"
    t.index ["helper_contact_id"], name: "index_helper_assignments_on_helper_contact_id"
    t.index ["helper_position_id"], name: "index_helper_assignments_on_helper_position_id"
  end

  create_table "helper_contacts", force: :cascade do |t|
    t.string "title"
    t.string "first_name"
    t.string "last_name"
    t.string "phone"
    t.string "email"
    t.string "category"
    t.string "own_crampons", default: "unknown", null: false
    t.string "crampon_size"
    t.text "notes"
    t.boolean "needs_review", default: false, null: false
    t.bigint "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "contact_id"
    t.index "lower((email)::text)", name: "index_helper_contacts_on_lower_email", unique: true, where: "(email IS NOT NULL)"
    t.index ["contact_id"], name: "index_helper_contacts_on_contact_id", unique: true
    t.index ["user_id"], name: "index_helper_contacts_on_user_id"
  end

  create_table "helper_participations", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "helper_contact_id", null: false
    t.string "request_status", default: "open", null: false
    t.string "friday_status"
    t.string "saturday_status"
    t.text "notes"
    t.bigint "contacted_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["contacted_by_id"], name: "index_helper_participations_on_contacted_by_id"
    t.index ["event_id", "helper_contact_id"], name: "index_helper_participations_on_event_id_and_helper_contact_id", unique: true
    t.index ["event_id"], name: "index_helper_participations_on_event_id"
    t.index ["helper_contact_id"], name: "index_helper_participations_on_helper_contact_id"
  end

  create_table "helper_positions", force: :cascade do |t|
    t.bigint "helper_area_id", null: false
    t.string "name", null: false
    t.string "section"
    t.text "description"
    t.text "starter_pack"
    t.text "equipment"
    t.string "default_day"
    t.string "default_meeting_time"
    t.integer "position", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.string "legacy_title"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["helper_area_id"], name: "index_helper_positions_on_helper_area_id"
    t.index ["legacy_title"], name: "index_helper_positions_on_legacy_title", unique: true, where: "(legacy_title IS NOT NULL)"
  end

  create_table "inventory_items", force: :cascade do |t|
    t.string "name", null: false
    t.string "size"
    t.integer "quantity", default: 0, null: false
    t.string "location", default: "Winterleiten", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_inventory_items_on_name"
  end

  create_table "invitations", force: :cascade do |t|
    t.bigint "rider_id"
    t.string "email", null: false
    t.string "token", null: false
    t.datetime "expires_at", null: false
    t.datetime "accepted_at"
    t.bigint "invited_by_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "role", default: "rider", null: false
    t.string "locale", default: "en", null: false
    t.integer "chat_room_ids", default: [], null: false, array: true
    t.string "permissions", default: [], null: false, array: true
    t.integer "lead_chat_room_ids", default: [], null: false, array: true
    t.index ["invited_by_id"], name: "index_invitations_on_invited_by_id"
    t.index ["rider_id"], name: "index_invitations_on_rider_id"
    t.index ["token"], name: "index_invitations_on_token", unique: true
  end

  create_table "pages", force: :cascade do |t|
    t.string "slug", null: false
    t.string "title_de", null: false
    t.string "title_en", null: false
    t.text "body_de", default: "", null: false
    t.text "body_en", default: "", null: false
    t.string "nav", default: "none", null: false
    t.integer "position", default: 0, null: false
    t.boolean "published", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_pages_on_slug", unique: true
  end

  create_table "push_subscriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.text "endpoint", null: false
    t.string "p256dh", null: false
    t.string "auth", null: false
    t.string "user_agent"
    t.datetime "last_sent_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["endpoint"], name: "index_push_subscriptions_on_endpoint", unique: true
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "registrations", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "category_id", null: false
    t.bigint "rider_id", null: false
    t.integer "start_number"
    t.datetime "waiver_signed_at"
    t.datetime "checked_in_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "legacy_id"
    t.integer "trial_number"
    t.json "qualification_times", default: [], null: false
    t.float "points"
    t.boolean "fee_paid", default: false, null: false
    t.boolean "atsx_season_license", default: false, null: false
    t.boolean "atsx_event_license", default: false, null: false
    t.integer "wr_rank"
    t.integer "wr_points"
    t.integer "wc_rank"
    t.integer "wc_points"
    t.index ["category_id", "rider_id"], name: "index_registrations_on_category_id_and_rider_id", unique: true
    t.index ["category_id", "start_number"], name: "index_registrations_on_category_id_and_start_number", unique: true, where: "(start_number IS NOT NULL)"
    t.index ["category_id"], name: "index_registrations_on_category_id"
    t.index ["event_id"], name: "index_registrations_on_event_id"
    t.index ["legacy_id"], name: "index_registrations_on_legacy_id", unique: true, where: "(legacy_id IS NOT NULL)"
    t.index ["rider_id"], name: "index_registrations_on_rider_id"
  end

  create_table "riders", force: :cascade do |t|
    t.string "firstname", null: false
    t.string "lastname", null: false
    t.string "nickname"
    t.boolean "female", default: false, null: false
    t.string "nation"
    t.date "birthday"
    t.string "email"
    t.string "organization"
    t.text "info"
    t.bigint "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "public_profile", default: false, null: false
    t.datetime "public_profile_consented_at"
    t.string "locale", default: "en", null: false
    t.integer "legacy_id"
    t.string "atsx_code"
    t.string "membership", default: "none", null: false
    t.date "membership_until"
    t.bigint "contact_id"
    t.bigint "guardian_user_id"
    t.index ["atsx_code"], name: "index_riders_on_atsx_code", unique: true, where: "(atsx_code IS NOT NULL)"
    t.index ["contact_id"], name: "index_riders_on_contact_id", unique: true
    t.index ["email"], name: "index_riders_on_email", unique: true
    t.index ["guardian_user_id"], name: "index_riders_on_guardian_user_id"
    t.index ["legacy_id"], name: "index_riders_on_legacy_id", unique: true, where: "(legacy_id IS NOT NULL)"
    t.index ["public_profile"], name: "index_riders_on_public_profile"
    t.index ["user_id"], name: "index_riders_on_user_id", unique: true
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "training_bookings", force: :cascade do |t|
    t.bigint "training_session_id", null: false
    t.bigint "rider_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "training_pass_id"
    t.index ["rider_id"], name: "index_training_bookings_on_rider_id"
    t.index ["training_pass_id"], name: "index_training_bookings_on_training_pass_id"
    t.index ["training_session_id", "rider_id"], name: "index_training_bookings_on_training_session_id_and_rider_id", unique: true
    t.index ["training_session_id"], name: "index_training_bookings_on_training_session_id"
  end

  create_table "training_passes", force: :cascade do |t|
    t.bigint "rider_id"
    t.string "kind", null: false
    t.string "tier", null: false
    t.integer "amount_cents", null: false
    t.integer "credits"
    t.date "valid_until"
    t.bigint "requested_session_id"
    t.string "stripe_session_id"
    t.string "stripe_payment_intent"
    t.datetime "paid_at"
    t.datetime "refunded_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "terms_accepted_at"
    t.index ["rider_id"], name: "index_training_passes_on_rider_id"
    t.index ["stripe_payment_intent"], name: "index_training_passes_on_stripe_payment_intent"
    t.index ["stripe_session_id"], name: "index_training_passes_on_stripe_session_id", unique: true
  end

  create_table "training_sessions", force: :cascade do |t|
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.integer "capacity"
    t.string "note"
    t.boolean "published", default: true, null: false
    t.datetime "cancelled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "created_by_id"
    t.index ["created_by_id"], name: "index_training_sessions_on_created_by_id"
    t.index ["starts_at"], name: "index_training_sessions_on_starts_at"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "role", default: "rider", null: false
    t.boolean "notify_announcements_push", default: true, null: false
    t.boolean "notify_announcements_email", default: true, null: false
    t.boolean "notify_chat_push", default: true, null: false
    t.boolean "notify_chat_email", default: false, null: false
    t.string "atsx_username"
    t.text "atsx_password"
    t.string "permissions", default: [], null: false, array: true
    t.datetime "last_sign_in_at"
    t.boolean "trainer", default: false, null: false
    t.string "wifi_username"
    t.text "wifi_password"
    t.datetime "wifi_issued_at"
    t.boolean "approval_pending", default: false, null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.index ["role"], name: "index_users_on_role"
    t.index ["wifi_username"], name: "index_users_on_wifi_username", unique: true
  end

  create_table "waiver_uploads", force: :cascade do |t|
    t.bigint "rider_id", null: false
    t.bigint "event_id", null: false
    t.string "status", default: "pending", null: false
    t.text "note"
    t.bigint "reviewed_by_id"
    t.datetime "reviewed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_waiver_uploads_on_event_id"
    t.index ["reviewed_by_id"], name: "index_waiver_uploads_on_reviewed_by_id"
    t.index ["rider_id", "event_id"], name: "index_waiver_uploads_on_rider_id_and_event_id", unique: true
    t.index ["rider_id"], name: "index_waiver_uploads_on_rider_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "categories", "events"
  add_foreign_key "chat_memberships", "chat_rooms"
  add_foreign_key "chat_memberships", "users"
  add_foreign_key "chat_messages", "chat_rooms"
  add_foreign_key "chat_messages", "users", on_delete: :nullify
  add_foreign_key "chat_reads", "chat_rooms"
  add_foreign_key "chat_reads", "users", on_delete: :cascade
  add_foreign_key "contact_distinct_pairs", "contacts", column: "first_id", on_delete: :cascade
  add_foreign_key "contact_distinct_pairs", "contacts", column: "second_id", on_delete: :cascade
  add_foreign_key "contacts", "users", on_delete: :nullify
  add_foreign_key "heat_entries", "heats"
  add_foreign_key "heat_entries", "registrations"
  add_foreign_key "heats", "categories"
  add_foreign_key "helper_assignments", "events"
  add_foreign_key "helper_assignments", "helper_contacts"
  add_foreign_key "helper_assignments", "helper_positions"
  add_foreign_key "helper_contacts", "contacts", on_delete: :nullify
  add_foreign_key "helper_contacts", "users"
  add_foreign_key "helper_participations", "events"
  add_foreign_key "helper_participations", "helper_contacts"
  add_foreign_key "helper_participations", "users", column: "contacted_by_id"
  add_foreign_key "helper_positions", "helper_areas"
  add_foreign_key "invitations", "riders"
  add_foreign_key "invitations", "users", column: "invited_by_id"
  add_foreign_key "push_subscriptions", "users"
  add_foreign_key "registrations", "categories"
  add_foreign_key "registrations", "events"
  add_foreign_key "registrations", "riders"
  add_foreign_key "riders", "contacts", on_delete: :nullify
  add_foreign_key "riders", "users"
  add_foreign_key "riders", "users", column: "guardian_user_id", on_delete: :nullify
  add_foreign_key "sessions", "users"
  add_foreign_key "training_bookings", "riders"
  add_foreign_key "training_bookings", "training_passes", on_delete: :nullify
  add_foreign_key "training_bookings", "training_sessions"
  add_foreign_key "training_passes", "riders"
  add_foreign_key "training_sessions", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "waiver_uploads", "events"
  add_foreign_key "waiver_uploads", "riders"
  add_foreign_key "waiver_uploads", "users", column: "reviewed_by_id"
end
