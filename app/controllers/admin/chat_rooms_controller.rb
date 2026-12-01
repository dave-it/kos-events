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

      def room_params
        permitted = params.expect(chat_room: [ :name_de, :name_en, :description_de, :description_en, :organizers_only, :restricted, :position,
                                                { audience: [], member_ids: [] } ])
        # Mitglieder nur aus den Rollen der Zielgruppe (die Zielgruppe der Änderung, sonst die bisherige).
        if permitted.key?(:member_ids)
          roles = permitted.key?(:audience) ? Array(permitted[:audience]).compact_blank : @room&.audience.to_a
          permitted[:member_ids] = User.where(id: permitted[:member_ids].compact_blank, role: roles).pluck(:id)
        end
        permitted
      end
  end
end
