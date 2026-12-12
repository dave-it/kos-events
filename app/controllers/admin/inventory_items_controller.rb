module Admin
  # Inventar am Lagerort Winterleiten (Steigeisen nach Größe, Funkgeräte, Westen ...) und der Abgleich mit
  # dem Bedarf der Helfer-Positionen eines Events.
  class InventoryItemsController < BaseController
    require_permission :helpers
    before_action :set_item, only: %i[update destroy]

    def index
      @events = Event.order(starts_at: :desc).to_a
      @event = @events.find { |event| event.id == params[:event_id].to_i } || @events.find { |event| event.helper_assignments.exists? } || @events.first
      @check = InventoryCheck.new(@event) if @event
      @items = InventoryItem.ordered
      @item = InventoryItem.new(quantity: 1)
    end

    def create
      @item = InventoryItem.new(item_params)
      if @item.save
        redirect_to admin_inventory_items_path(event_id: params[:event_id].presence), notice: t("flash.inventory.created", name: label(@item))
      else
        redirect_to admin_inventory_items_path(event_id: params[:event_id].presence), alert: @item.errors.full_messages.to_sentence
      end
    end

    def update
      if @item.update(item_params)
        redirect_to admin_inventory_items_path(event_id: params[:event_id].presence), notice: t("flash.inventory.saved", name: label(@item))
      else
        redirect_to admin_inventory_items_path(event_id: params[:event_id].presence), alert: @item.errors.full_messages.to_sentence
      end
    end

    def destroy
      @item.destroy!
      redirect_to admin_inventory_items_path(event_id: params[:event_id].presence), notice: t("flash.inventory.deleted", name: label(@item)), status: :see_other
    end

    private
      def set_item = @item = InventoryItem.find(params[:id])
      def item_params = params.expect(inventory_item: %i[name size quantity location notes])
      def label(item) = [ item.name, item.size ].compact_blank.join(" ")
  end
end
