module Admin
  class RidersController < BaseController
    require_permission :riders
    before_action :set_rider, only: %i[show invite update]

    def index
      @riders = Rider.includes(user: :push_subscriptions).order(:lastname, :firstname)
    end

    def show
    end

    def new
      @rider = Rider.new
    end

    def create
      @rider = Rider.new(rider_params)
      if @rider.save
        if Rails.configuration.x.login_open
          send_invitation(@rider)
          redirect_to admin_rider_path(@rider), notice: t("flash.riders.created")
        else
          redirect_to admin_rider_path(@rider), notice: t("flash.riders.created_without_invitation")
        end
      else
        render :new, status: :unprocessable_entity
      end
    end

    # Mitgliedschaft pflegen (Art und Ablaufdatum).
    def update
      if @rider.update(params.expect(rider: %i[membership membership_until]))
        redirect_to admin_rider_path(@rider), notice: t("flash.riders.membership_saved")
      else
        redirect_to admin_rider_path(@rider), alert: @rider.errors.full_messages.to_sentence
      end
    end

    def invite
      if !Rails.configuration.x.login_open
        redirect_to admin_rider_path(@rider), alert: t("flash.riders.login_closed")
      elsif @rider.email.blank?
        redirect_to admin_rider_path(@rider), alert: t("flash.riders.is_child")
      elsif @rider.registered?
        redirect_to admin_rider_path(@rider), alert: t("flash.riders.already_registered")
      else
        send_invitation(@rider)
        redirect_to admin_rider_path(@rider), notice: t("flash.riders.reinvited")
      end
    end

    private
      def set_rider = @rider = Rider.find(params[:id])

      def send_invitation(rider)
        invitation = rider.invite!(by: current_user)
        InvitationMailer.invite(invitation).deliver_later
      end

      def rider_params
        params.expect(rider: %i[firstname lastname email nickname nation birthday organization locale])
      end
  end
end
