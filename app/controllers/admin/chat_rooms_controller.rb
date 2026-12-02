module Admin
  class ChatRoomsController < BaseController
    require_permission :chat
    before_action :set_room, only: %i[edit update destroy]

    def index
      @rooms = ChatRoom.ordered
    end

    def new
      @room = ChatRoom.new(audience: %w[rider])
    end

    def create
      @room = ChatRoom.new(room_params)
      if @room.save
        redirect_to admin_chat_rooms_path, notice: t("flash.chat_rooms.created")
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @room.update(room_params)
        update_leads
        redirect_to admin_chat_rooms_path, notice: t("flash.chat_rooms.saved")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @room.destroy!
      redirect_to admin_chat_rooms_path, notice: t("flash.chat_rooms.deleted")
    end

    private
      def set_room = @room = ChatRoom.find(params[:id])

      # Teamleiter der Gruppe: nur aus den Mitgliedern, nur wenn das Formular sie mitschickt.
      def update_leads
        return unless params[:chat_room]&.key?(:lead_ids)

        lead_ids = Array(params[:chat_room][:lead_ids]).compact_blank.map(&:to_i)
        @room.memberships.update_all(lead: false)
        @room.memberships.where(user_id: lead_ids).update_all(lead: true)
      end

      def room_params
        permitted = params.expect(chat_room: [ :name_de, :name_en, :description_de, :description_en, :organizers_only, :restricted, :position,
                                                :contact_category, { audience: [], member_ids: [], lead_ids: [] } ])
        # Mitglieder nur aus den Rollen der Zielgruppe (die Zielgruppe der Änderung, sonst die bisherige).
        if permitted.key?(:member_ids)
          roles = permitted.key?(:audience) ? Array(permitted[:audience]).compact_blank : @room&.audience.to_a
          permitted[:member_ids] = User.where(id: permitted[:member_ids].compact_blank, role: roles).pluck(:id)
        end
        permitted.except(:lead_ids) # Teamleiter setzt update_leads
      end
  end
end
