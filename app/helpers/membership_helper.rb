module MembershipHelper
  # z. B. "Reguläres Mitglied bis 31.12.2026", "Unterstützendes Mitglied (abgelaufen am …)" oder "Kein Mitglied".
  def membership_label(rider)
    state = rider.membership_state
    return t("membership.none") if state == :none

    kind = t("membership.kinds.#{rider.membership}")
    return kind unless rider.membership_until

    t("membership.#{state}", kind: kind, date: l(rider.membership_until))
  end
end
