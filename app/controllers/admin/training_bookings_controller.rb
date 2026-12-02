module Admin
  class TrainingBookingsController < BaseController
    require_permission :trainings

    def destroy
      session = TrainingSession.find(params[:training_id])
      session.bookings.find(params[:id]).destroy!
      redirect_to admin_training_path(session), notice: t("flash.trainings.participant_removed"), status: :see_other
    end
  end
end
