# Stand des Waivers eines Fahrers für ein Event, wie ihn Fahrer und Team sehen:
# :done (unterschrieben bestätigt), :review (hochgeladen, wartet aufs Team),
# :rejected (Team hat abgelehnt) oder :open.
class WaiverStatus
  def self.for(rider, event, registrations: nil, upload: :load)
    registrations ||= rider.registrations.where(event_id: event.id).to_a
    upload = WaiverUpload.find_by(rider_id: rider.id, event_id: event.id) if upload == :load

    return :done if registrations.any?(&:waiver_signed?)
    return :review if upload&.pending?
    return :rejected if upload&.rejected?

    :open
  end
end
