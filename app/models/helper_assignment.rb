# Besetzung einer Position bei einem Event: wer, an welchem Tag, wann und wo Treffpunkt ist.
class HelperAssignment < ApplicationRecord
  belongs_to :event
  belongs_to :helper_position
  belongs_to :helper_contact, optional: true

  validates :day, inclusion: { in: HelperPosition::DAYS }, allow_nil: true

  # Legt für jede aktive Position, die dem Event noch fehlt, eine freie Zeile an. Tag und Treffzeit
  # kommen aus der Vorlage: Freitag ist der erste Renntag, Samstag der zweite.
  def self.generate_for(event)
    existing = event.helper_assignments.pluck(:helper_position_id).to_set
    HelperPosition.active.find_each.filter_map do |position|
      next if existing.include?(position.id)

      create!(event: event, helper_position: position, day: position.default_day, meeting_at: meeting_at(event, position))
    end
  end

  def self.meeting_at(event, position)
    return unless position.default_meeting_time

    offset = position.default_day == "saturday" ? 1 : 0
    hours, minutes = position.default_meeting_time.split(":").map(&:to_i)
    Time.zone.local(event.starts_at.year, event.starts_at.month, event.starts_at.day, hours, minutes) + offset.days
  end
end
