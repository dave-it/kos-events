# Hochgeladene, unterschriebene Verzichtserklärungen (Waiver): eine pro Fahrer und Event.
# Die Datei liegt in Active Storage, das Team prüft und bestätigt sie.
class CreateWaiverUploads < ActiveRecord::Migration[8.1]
  def change
    create_table :waiver_uploads do |t|
      t.references :rider, null: false, foreign_key: true
      t.references :event, null: false, foreign_key: true
      t.string :status, null: false, default: "pending"
      t.text :note
      t.references :reviewed_by, foreign_key: { to_table: :users }
      t.datetime :reviewed_at
      t.timestamps
    end
    add_index :waiver_uploads, %i[rider_id event_id], unique: true
  end
end
