class AddWifiAccessToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :wifi_username, :string
    add_column :users, :wifi_password, :text
    add_column :users, :wifi_issued_at, :datetime
    add_index :users, :wifi_username, unique: true
  end
end
