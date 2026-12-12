class CreateInventoryItems < ActiveRecord::Migration[8.1]
  def change
    create_table :inventory_items do |t|
      t.string :name, null: false
      t.string :size
      t.integer :quantity, null: false, default: 0
      t.string :location, null: false, default: "Winterleiten"
      t.text :notes
      t.timestamps
    end
    add_index :inventory_items, :name
  end
end
