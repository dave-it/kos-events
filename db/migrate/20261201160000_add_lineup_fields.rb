# Felder für die Aufstellung (Lineup): Lizenz, Startgebühr, Ranglisten und die ATSX-IDs.
class AddLineupFields < ActiveRecord::Migration[8.1]
  def change
    change_table :registrations do |t|
      t.boolean :fee_paid, default: false, null: false
      t.boolean :atsx_season_license, default: false, null: false
      t.boolean :atsx_event_license, default: false, null: false
      t.integer :wr_rank
      t.integer :wr_points
      t.integer :wc_rank
      t.integer :wc_points
    end

    add_column :riders, :atsx_code, :string
    add_index :riders, :atsx_code, unique: true, where: "atsx_code IS NOT NULL"

    add_column :events, :atsx_event_id, :integer
  end
end
