# Eine Helfergruppe im Chat kann zu einer Kategorie der Kontaktliste gehören (z. B. "Streaming" zu "Stream").
# Deren Teamleiter verwalten dann auch die Kontakte dieser Kategorie. Eine Einladung kann die
# Teamleitung schon vormerken, sie gilt ab der Annahme.
class LinkChatGroupsToContactCategories < ActiveRecord::Migration[8.1]
  def change
    add_column :chat_rooms, :contact_category, :string
    add_column :invitations, :lead_chat_room_ids, :integer, array: true, default: [], null: false
  end
end
