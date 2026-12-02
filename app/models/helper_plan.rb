# Einsatzplan eines Events für die Verwaltung: alle Besetzungen nach Bereich, mit Zählern.
class HelperPlan
  Stats = Data.define(:total, :filled, :open_count)

  attr_reader :event

  def initialize(event)
    @event = event
  end

  def assignments
    @assignments ||= event.helper_assignments.includes(:helper_contact, helper_position: :area).to_a
                          .sort_by { |a| [ a.helper_position.area.position, a.helper_position.area.name, a.helper_position.position, a.meeting_at || Time.zone.at(0), a.id ] }
  end

  # [[Bereich, [Besetzungen]], ...] in der Reihenfolge der Bereiche.
  def by_area = assignments.group_by { |a| a.helper_position.area }.to_a

  def stats
    filled = assignments.count { |a| a.helper_contact_id.present? }
    Stats.new(total: assignments.size, filled: filled, open_count: assignments.size - filled)
  end

  def contacts = @contacts ||= HelperContact.ordered.to_a

  # Aktive Positionen, die dem Event noch fehlen, für "Position hinzufügen".
  def missing_positions
    taken = assignments.map(&:helper_position_id).to_set
    HelperPosition.active.ordered.reject { |position| taken.include?(position.id) }
  end
end
