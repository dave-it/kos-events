# Fahrer kaufen Einzeltraining, 5er- oder Saisonkarte über Stripe Checkout.
class TrainingPassesController < ApplicationController
  layout "app"
  before_action :require_rider
  before_action :require_stripe
  before_action :set_session, only: %i[new create]

  def new
    @rider = current_user.rider
    @passes = TrainingPass::CREDITS.keys.filter_map do |kind|
      pass = TrainingPass.build_for(@rider, kind, session: @session)
      pass if pass.tier && (kind != "season" || !@session || pass.covers?(@session))
    end
  end

  def create
    pass = TrainingPass.build_for(current_user.rider, params[:kind].to_s, session: @session)
    return redirect_to new_training_pass_path(training_id: @session&.id), alert: t("flash.trainings.pass_invalid") unless pass.valid?

    return redirect_to new_training_pass_path(training_id: @session&.id), alert: t("flash.trainings.terms_missing") unless params[:terms] == "1"

    pass.terms_accepted_at = Time.current
    pass.save!
    checkout = StripeClient.new.create_checkout_session(checkout_params(pass))
    pass.update!(stripe_session_id: checkout.fetch("id"))
    redirect_to checkout.fetch("url"), allow_other_host: true, status: :see_other
  rescue StripeClient::Error => e
    Rails.logger.error(e.message)
    redirect_to trainings_path, alert: t("flash.trainings.payment_unavailable"), status: :see_other
  end

  # Rückkehr von Stripe: gleich nachfragen, falls der Webhook noch nicht da war.
  def success
    pass = TrainingPass.find_by!(rider: current_user.rider, stripe_session_id: params[:session_id].to_s)
    unless pass.paid_at
      checkout = StripeClient.new.checkout_session(pass.stripe_session_id)
      pass.fulfill!(checkout["payment_intent"]) if checkout["payment_status"] == "paid" && checkout["amount_total"] == pass.amount_cents
    end
    redirect_to trainings_path, notice: t(pass.paid_at ? "flash.trainings.paid" : "flash.trainings.payment_pending")
  rescue StripeClient::Error
    redirect_to trainings_path, notice: t("flash.trainings.payment_pending")
  end

  private
    def require_stripe
      redirect_to trainings_path unless StripeClient.enabled?
    end

    def set_session
      @session = TrainingSession.visible.find_by(id: params[:training_id]) if params[:training_id].present?
      @session = nil unless @session&.open?
    end

    def checkout_params(pass)
      {
        "mode" => "payment",
        "locale" => I18n.locale.to_s,
        "customer_email" => current_user.email_address,
        "client_reference_id" => pass.id.to_s,
        "success_url" => "#{success_training_passes_url}?session_id={CHECKOUT_SESSION_ID}",
        "cancel_url" => trainings_url,
        "line_items[0][quantity]" => "1",
        "line_items[0][price_data][currency]" => "eur",
        "line_items[0][price_data][unit_amount]" => pass.amount_cents.to_s,
        "line_items[0][price_data][product_data][name]" => "Ice Cross Austria: #{t("training_passes.kinds.#{pass.kind}")}"
      }
    end
end
