require "test_helper"

class TrainingPassTest < ActiveSupport::TestCase
  setup do
    @rider = riders(:anna)
    @rider.update!(birthday: Date.new(1990, 1, 1), membership: "none")
    @session = TrainingSession.create!(starts_at: 3.days.from_now)
  end

  def buy(kind = "single", paid: true)
    p = TrainingPass.build_for(@rider, kind)
    p.paid_at = Time.current if paid
    p.tap(&:save!)
  end

  test "Preisgruppe nach Alter und Mitgliedschaft" do
    assert_equal 4000, TrainingPass.build_for(@rider, "single").amount_cents
    @rider.membership = "regular"
    assert_equal 12900, TrainingPass.build_for(@rider, "five").amount_cents
    @rider.birthday = 10.years.ago.to_date
    assert_equal 17000, TrainingPass.build_for(@rider, "season").amount_cents
    @rider.birthday = nil
    assert_not TrainingPass.build_for(@rider, "single").valid?
  end

  test "ohne Guthaben keine Buchung, Guthaben wird verbraucht und bei Absage frei" do
    assert_raises(TrainingSession::NotBookable) { @session.book!(@rider, paid: true) }
    single = buy
    @session.book!(@rider, paid: true)
    assert_equal 0, single.remaining
    other = TrainingSession.create!(starts_at: 5.days.from_now)
    assert_raises(TrainingSession::NotBookable) { other.book!(@rider, paid: true) }
    @session.cancel!
    assert_equal 1, single.remaining
    other.book!(@rider, paid: true)
    assert_equal 0, single.remaining
  end

  test "Zahlung bucht den gewünschten Termin genau einmal" do
    p = TrainingPass.build_for(@rider, "five", session: @session)
    p.save!
    2.times { p.fulfill!("pi_1") }
    assert_equal 1, @session.bookings.count
    assert_equal 4, p.remaining
  end

  test "Saisonkarte gilt bis Ende April" do
    season = buy("season")
    assert season.covers?(TrainingSession.new(starts_at: season.valid_until.in_time_zone))
    assert_not season.covers?(TrainingSession.new(starts_at: season.valid_until.in_time_zone + 2.days))
    assert_equal Date.new(2027, 4, 30), TrainingPass.season_end(Date.new(2026, 12, 29))
  end
end
