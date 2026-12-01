# Wann die Aufstellung zuletzt mit ATSX abgeglichen wurde.
class AddAtsxSyncedAtToEvents < ActiveRecord::Migration[8.1]
  def change
    add_column :events, :atsx_synced_at, :datetime
  end
end
