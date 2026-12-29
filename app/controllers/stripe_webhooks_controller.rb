# Meldungen von Stripe (Zahlung eingegangen, Erstattung). Ohne Anmeldung, dafür mit geprüfter Signatur.
class StripeWebhooksController < ActionController::API
  def create
    payload = request.raw_post
    return head :bad_request unless StripeClient.valid_signature?(payload, request.headers["Stripe-Signature"])

    event = JSON.parse(payload)
    object = event.dig("data", "object") || {}
    case event["type"]
    when "checkout.session.completed", "checkout.session.async_payment_succeeded"
      pass = TrainingPass.find_by(stripe_session_id: object["id"])
      pass.fulfill!(object["payment_intent"]) if pass && object["payment_status"] == "paid" && object["amount_total"] == pass.amount_cents
    when "charge.refunded"
      # Nur vollständige Erstattungen sperren die Karte.
      if object["refunded"] && object["payment_intent"].present?
        TrainingPass.where(stripe_payment_intent: object["payment_intent"]).update_all(refunded_at: Time.current)
      end
    end
    head :ok
  end
end
