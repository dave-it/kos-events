# Legt die Helfer-Kanäle aus db/content/chat_rooms.yml auf bestehenden Installationen an.
# Ankündigungen und Zeitplan & Briefing gelten ab jetzt getrennt für Fahrer und Helfer: Die bisher
# gemeinsamen Kanäle bleiben nur für Fahrer, die Helfer bekommen eigene. Sonst bleiben vorhandene
# Kanäle (auch im Team-Bereich geänderte) unverändert.
class AddHelperChatRooms < ActiveRecord::Migration[8.1]
  class ChatRoom < ActiveRecord::Base; end

  def up
    return if Rails.env.test?
    return unless ChatRoom.exists? # neue Installationen bekommen alles über db:seed

    YAML.safe_load_file(Rails.root.join("db/content/chat_rooms.yml")).each do |attrs|
      ChatRoom.find_or_create_by!(name_de: attrs.fetch("name_de")) { |room| room.assign_attributes(attrs) }
    end

    execute <<~SQL
      UPDATE chat_rooms SET audience = array_remove(array_remove(audience, 'helper'), 'visitor')
      WHERE name_de IN ('Ankündigungen', 'Zeitplan & Briefing')
    SQL
  end

  def down
  end
end
