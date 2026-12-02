require "csv"

# Importiert die Helfer-Positionen und die Helfer-Kontakte aus CSV-Dateien (Export der alten Tabellen).
# Wiederholbar: Positionen werden über den ursprünglichen Titel, Kontakte über E-Mail oder Namen wiedergefunden.
# Es werden nur Zähler zurückgegeben, nie personenbezogene Daten.
class HelperImport
  Result = Struct.new(:created, :updated, :skipped, :assignments, keyword_init: true) do
    def to_s = "#{created} neu, #{updated} aktualisiert, #{skipped} übersprungen#{", #{assignments} Besetzungen" if assignments.to_i.positive?}"
  end

  AREA_FIXES = { "Organisiation" => "Organisation" }.freeze
  DAY_WORDS = { "Freitag" => "friday", "Samstag" => "saturday", "Fr & Sa" => "both" }.freeze
  CRAMPONS = { "JA" => "yes", "NEIN" => "no" }.freeze
  REQUEST_STATUS = { "Zugesagt" => "accepted", "Kontaktiert" => "contacted", "Abgesagt" => "declined", "Vielleicht" => "maybe" }.freeze
  DAY_STATUS = { "Ja" => "yes", "Nein" => "no", "Vielleicht" => "maybe", "Kontaktiert" => "contacted" }.freeze

  # Titel wie "6_Rennen_Haus_K-OS Operator_Freitag" -> Reihenfolge, Bereich, Ort, Name, Tag.
  def self.parse_title(title)
    parts = title.to_s.split("_").map(&:strip).compact_blank
    order = parts.shift.to_i
    area = parts.shift.to_s
    day = DAY_WORDS[parts.pop] if DAY_WORDS.key?(parts.last)
    name = parts.pop
    { order: order, area: AREA_FIXES.fetch(area, area), section: parts.join(" · ").presence, name: name, day: day }
  end

  def self.positions(io, event: nil)
    new(event).positions(io)
  end

  def self.contacts(io, event: nil)
    new(event).contacts(io)
  end

  def initialize(event = nil)
    @event = event
  end

  def positions(io)
    result = Result.new(created: 0, updated: 0, skipped: 0, assignments: 0)
    areas = {}
    rows(io).each_with_index do |row, index|
      title = row["Title"].to_s.strip
      parsed = self.class.parse_title(title)
      next result.skipped += 1 if parsed[:area].blank? || parsed[:name].blank?

      area = areas[parsed[:area]] ||= HelperArea.find_or_create_by!(name: parsed[:area]) { |a| a.position = parsed[:order] }
      position = HelperPosition.find_or_initialize_by(legacy_title: title)
      new_record = position.new_record?
      position.assign_attributes(
        area: area, name: parsed[:name], section: parsed[:section], position: index,
        description: clean(row["Beschreibung"]), starter_pack: clean(row["Starterpacket"]), equipment: clean(row["Equipment"]),
        default_day: parsed[:day] || DAY_WORDS[row["Tag"].to_s.strip], default_meeting_time: row["Treffpunkt"].to_s[/\d{1,2}:\d{2}\z/]&.rjust(5, "0")
      )
      position.save!
      new_record ? result.created += 1 : result.updated += 1
      result.assignments += assign(position, row["Name"], meeting_at(row["Treffpunkt"], position)) if @event
    end
    result
  end

  def contacts(io)
    result = Result.new(created: 0, updated: 0, skipped: 0, assignments: 0)
    rows(io).each do |row|
      contact = find_contact(row) || HelperContact.new
      new_record = contact.new_record?
      contact.assign_attributes(
        title: row["Titel"], first_name: row["Vorname"], last_name: row["Nachname"], phone: row["Telefonnummer"], email: row["Email"],
        category: row["Kategorie"], own_crampons: CRAMPONS.fetch(row["Hat selbst Steigeisen"].to_s.strip.upcase, "unknown"),
        crampon_size: row["Steigeisengröße"], notes: clean(row["Zusatzinformationen"]),
        needs_review: row["Neue Daten"].to_s.strip.casecmp?("true")
      )
      if contact.save
        new_record ? result.created += 1 : result.updated += 1
        participate(contact, row) if @event
      else
        result.skipped += 1
      end
    end
    HelperContact.link_accounts!
    result
  end

  private
    def rows(io)
      text = io.read.to_s.dup.force_encoding("UTF-8").delete_prefix("﻿")
      CSV.parse(text, headers: true, header_converters: ->(header) { header.to_s.strip }).reject { |row| row.fields.all?(&:blank?) }
    end

    # Zeilen sauber trennen, leere Zeilen und Leerzeichen am Rand entfernen.
    def clean(text) = text.to_s.lines.map(&:strip).compact_blank.join("\n").presence

    def find_contact(row)
      email = row["Email"].to_s.strip.downcase.presence
      first = row["Vorname"].to_s.squish
      last = row["Nachname"].to_s.squish
      (HelperContact.where("LOWER(email) = ?", email).first if email) ||
        (HelperContact.where("LOWER(first_name) = ? AND LOWER(last_name) = ?", first.downcase, last.downcase).first if first.present? && last.present?) ||
        (HelperContact.where(title: row["Titel"].to_s.squish).where(first_name: nil, last_name: nil).first if row["Titel"].present? && first.blank? && last.blank?)
    end

    def participate(contact, row)
      participation = HelperParticipation.find_or_initialize_by(event: @event, helper_contact: contact)
      participation.assign_attributes(
        request_status: REQUEST_STATUS.fetch(row["Angefragt"].to_s.strip, "open"),
        friday_status: DAY_STATUS[row["Status Freitag"].to_s.strip], saturday_status: DAY_STATUS[row["Status Samstag"].to_s.strip],
        notes: clean(row["Anfragenotizen"])
      )
      participation.save!
    end

    # Treffpunkt mit Datum und Uhrzeit ("19.01.2024 16:30") gilt genau so, sonst rechnet die Vorlage ab dem Eventbeginn.
    def meeting_at(text, position)
      parsed = Time.zone.strptime(text.to_s.strip, "%d.%m.%Y %H:%M") if text.to_s.strip.match?(/\A\d{1,2}\.\d{1,2}\.\d{4} \d{1,2}:\d{2}\z/)
      parsed || HelperAssignment.meeting_at(@event, position)
    end

    # Letztjährige Besetzung (Spalte "Name" der Positionstabelle): Kontakt über den Namen suchen, sonst anlegen.
    def assign(position, names, meeting_at)
      names.to_s.split(/\s*[,\/]\s*|\n/).compact_blank.sum do |full_name|
        first, last = full_name.strip.split(/\s+/, 2)
        next 0 if last.blank?

        contact = HelperContact.where("LOWER(first_name) = ? AND LOWER(last_name) = ?", first.downcase, last.downcase).first ||
                  HelperContact.create!(first_name: first, last_name: last)
        assignment = HelperAssignment.find_or_initialize_by(event: @event, helper_position: position, helper_contact: contact)
        next 0 unless assignment.new_record?

        assignment.update!(day: position.default_day, meeting_at: meeting_at)
        1
      end
    end
end
