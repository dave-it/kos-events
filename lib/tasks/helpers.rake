# Import der Helfer-Positionen und -Kontakte aus CSV-Dateien. Die Dateien enthalten personenbezogene Daten
# und gehören nie ins Repository. Pfad "-" liest von der Standardeingabe, z. B. auf dem Server:
#   ssh sirius 'cd ~/kos-events && docker compose exec -T web bin/rails "helpers:import_contacts[-]"' < kontakte.csv
namespace :helpers do
  desc "Positionen importieren: helpers:import_positions[pfad.csv,event_id]. Mit Event-ID auch die Besetzung des Events."
  task :import_positions, %i[path event_id] => :environment do |_task, args|
    event = Event.find(args[:event_id]) if args[:event_id].present?
    puts "Positionen: #{HelperImport.positions(open_csv(args[:path]), event: event)}"
  end

  desc "Kontakte importieren: helpers:import_contacts[pfad.csv,event_id]. Mit Event-ID auch Anfrage und Verfügbarkeit."
  task :import_contacts, %i[path event_id] => :environment do |_task, args|
    event = Event.find(args[:event_id]) if args[:event_id].present?
    puts "Kontakte: #{HelperImport.contacts(open_csv(args[:path]), event: event)}"
  end

  def open_csv(path)
    abort "Pfad zur CSV-Datei fehlt (oder - für die Standardeingabe)" if path.blank?
    path == "-" ? $stdin : File.open(path, "r:UTF-8")
  end
end
