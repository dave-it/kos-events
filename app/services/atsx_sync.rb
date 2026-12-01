# Gleicht die Aufstellung eines Events mit den Anmeldungen bei ATSX ab.
#
# - Neue Anmeldungen werden angelegt, Fahrer über ATSX-Code, E-Mail oder Namen gefunden (sonst neu angelegt).
# - Lizenz, Gebühr und Ranglisten werden nur "nach oben" übernommen: Was das Team schon von Hand
#   abgehakt hat (z. B. Gebühr vor Ort bezahlt), setzt der Abgleich nie zurück.
# - Nichts wird gelöscht. Wer bei ATSX fehlt, bleibt in der Aufstellung.
class AtsxSync
  class NotConfigured < StandardError
    attr_reader :reason

    def initialize(reason)
      @reason = reason
      super("ATSX nicht eingerichtet: #{reason}")
    end
  end

  Skipped = Data.define(:name, :reason)
  Result = Data.define(:created, :updated, :riders_created, :skipped)

  def initialize(event, user, client: nil)
    @event = event
    @user = user
    @client = client
  end

  def call
    raise NotConfigured, :login unless @user.atsx_configured?
    raise NotConfigured, :event unless @event.atsx_event_id

    entries = client.registrations(@event.atsx_event_id)
    @created = @updated = @riders_created = 0
    @skipped = []
    @categories = @event.categories.index_by { |c| c.name.strip.downcase }

    entries.each { |entry| import(entry) }
    @event.update_columns(atsx_synced_at: Time.current)
    Result.new(created: @created, updated: @updated, riders_created: @riders_created, skipped: @skipped)
  end

  private
    def client
      @client ||= AtsxClient.new(username: @user.atsx_username, password: @user.atsx_password)
    end

    def import(entry)
      name = [ entry["firstname"], entry["lastname"] ].compact_blank.join(" ").presence || "?"
      category = @categories[entry["category"].to_s.strip.downcase]
      return skip(name, :unknown_category) unless category

      rider = find_rider(entry) || create_rider(entry, name)
      return unless rider

      registration = @event.registrations.find_or_initialize_by(category: category, rider: rider)
      apply(registration, entry)
      new_record = registration.new_record?
      changed = registration.changed?
      registration.save!
      if new_record then @created += 1
      elsif changed then @updated += 1
      end
    rescue ActiveRecord::RecordInvalid
      skip(name, :invalid)
    end

    def apply(registration, entry)
      registration.fee_paid ||= truthy(entry["paidRegistrationFee"])
      registration.atsx_season_license ||= truthy(entry["hasSeasonLicense"])
      registration.atsx_event_license ||= truthy(entry["paidEventLicense"])
      registration.wc_rank = number(entry["worldChampionshipRank"]) || registration.wc_rank
      registration.wc_points = number(entry["worldChampionshipPoints"]) || registration.wc_points
      registration.wr_rank = number(entry["worldRankingRank"]) || registration.wr_rank
      registration.wr_points = number(entry["worldRankingPoints"]) || registration.wr_points

      bib = number(entry["bib"])
      if bib&.positive? && registration.start_number != bib && number_free?(registration, bib)
        registration.start_number = bib
      end
    end

    def number_free?(registration, bib)
      Registration.where(category_id: registration.category.id, start_number: bib).where.not(id: registration.id).none?
    end

    # Reihenfolge: ATSX-Code, E-Mail, dann Vor- und Nachname (nur wenn eindeutig).
    def find_rider(entry)
      code = entry["code"].to_s.strip.upcase.presence
      rider = Rider.find_by(atsx_code: code) if code
      rider ||= Rider.find_by(email: entry["email"].to_s.strip.downcase) if entry["email"].present?
      rider ||= rider_by_name(entry)
      remember_code(rider, code) if rider
      rider
    end

    def rider_by_name(entry)
      first = entry["firstname"].to_s.squish.downcase
      last = entry["lastname"].to_s.squish.downcase
      return if first.blank? || last.blank?

      matches = Rider.where("lower(firstname) = ? AND lower(lastname) = ?", first, last).limit(2).to_a
      matches.first if matches.size == 1
    end

    def remember_code(rider, code)
      return if code.blank? || rider.atsx_code.present?
      return if Rider.exists?(atsx_code: code)

      rider.update_columns(atsx_code: code)
    end

    def create_rider(entry, name)
      email = entry["email"].to_s.strip.downcase
      return skip(name, :no_email) if email.blank?

      code = entry["code"].to_s.strip.upcase.presence
      rider = Rider.create!(
        firstname: proper(entry["firstname"]), lastname: proper(entry["lastname"]), email: email,
        nation: entry["nation"].presence, female: entry["gender"].to_s.upcase != "M",
        birthday: parse_date(entry["birthday"]), atsx_code: (code if code && !Rider.exists?(atsx_code: code))
      )
      @riders_created += 1
      rider
    rescue ActiveRecord::RecordInvalid
      skip(name, :invalid)
    end

    def skip(name, reason)
      @skipped << Skipped.new(name: name, reason: reason)
      nil
    end

    # "VAN WIJHE" -> "Van Wijhe"
    def proper(value) = value.to_s.downcase.split.map(&:capitalize).join(" ")
    def truthy(value) = ActiveModel::Type::Boolean.new.cast(value) || false
    def number(value)
      value.to_s.to_f.round if value.present?
    end

    def parse_date(value)
      Date.parse(value.to_s) if value.present?
    rescue Date::Error
      nil
    end
end
