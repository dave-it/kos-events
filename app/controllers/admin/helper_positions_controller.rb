module Admin
  # Positions-Vorlagen: Beschreibung, Starterpaket, Ausrüstung, üblicher Tag und Treffzeit.
  class HelperPositionsController < BaseController
    require_permission :helpers
    before_action :set_position, only: %i[edit update destroy]

    def index
      @areas = HelperArea.ordered.includes(:positions)
    end

    def new
      @position = HelperPosition.new(default_day: nil, active: true)
    end

    def create
      @position = HelperPosition.new
      save_position redirect_notice: t("flash.helper_positions.created"), failure: :new
    end

    def edit
    end

    def update
      save_position redirect_notice: t("flash.helper_positions.saved"), failure: :edit
    end

    # Positionen mit Besetzungen werden nur deaktiviert.
    def destroy
      if @position.destroy
        redirect_to admin_helper_positions_path, notice: t("flash.helper_positions.deleted"), status: :see_other
      else
        @position.update!(active: false)
        redirect_to admin_helper_positions_path, notice: t("flash.helper_positions.deactivated"), status: :see_other
      end
    end

    private
      def set_position = @position = HelperPosition.find(params[:id])

      def save_position(redirect_notice:, failure:)
        attributes = params.expect(helper_position: %i[helper_area_id name section description starter_pack equipment default_day default_meeting_time active])
        new_area = params[:new_area].to_s.squish
        area = new_area.present? ? HelperArea.find_or_create_by!(name: new_area) { |a| a.position = HelperArea.maximum(:position).to_i + 1 } : nil
        @position.assign_attributes(attributes.merge(area ? { helper_area_id: area.id } : {}))
        @position.default_day = nil if @position.default_day.blank?
        @position.section = nil if @position.section.blank?
        if @position.save
          redirect_to admin_helper_positions_path, notice: redirect_notice
        else
          render failure, status: :unprocessable_entity
        end
      end
  end
end
