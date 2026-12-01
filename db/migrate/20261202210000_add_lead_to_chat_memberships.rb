# Teamleiter einer Gruppe: dürfen in ihrer Gruppe auch dort schreiben, wo sonst nur Organisatoren
# schreiben, Nachrichten löschen und die Mitglieder der Gruppe verwalten.
class AddLeadToChatMemberships < ActiveRecord::Migration[8.1]
  def change
    add_column :chat_memberships, :lead, :boolean, default: false, null: false
  end
end
