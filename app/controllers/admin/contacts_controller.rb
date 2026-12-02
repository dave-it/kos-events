module Admin
  # Alle Personen an einem Ort: Fahrer, Helfer, beides oder nur Verwaltung. Wer nur eines der Rechte
  # "Fahrer" oder "Helfer" hat, sieht nur diesen Teil. Zusammenführen braucht beide Rechte.
  class ContactsController < BaseController
    require_permission :riders, :helpers
    before_action :require_full_access, only: %i[duplicates merge distinct]
    before_action :set_contact, only: %i[edit update destroy]

    KINDS = %w[riders helpers both admin_only account].freeze

    def index
      @q = params[:q].to_s.strip
      @kind = params[:kind].presence_in(KINDS)
      all = visible_contacts.includes(rider: :user, helper_contact: :user).ordered.to_a
      @counts = KINDS.to_h { |kind| [ kind, all.count { |c| kind?(c, kind) } ] }
      @total = all.size
      needle = Contact.name_key(@q)&.split
      @contacts = all.select do |c|
        (@kind.nil? || kind?(c, @kind)) &&
          (needle.nil? || needle.all? { |word| searchable(c).include?(word) })
      end
      @duplicate_count = full_access? ? Contact.duplicate_pairs.size : 0
    end

    def new
      @contact = Contact.new
    end

    # Kontakte ohne Profil, nur für die Verwaltung.
    def create
      @contact = Contact.new(contact_params)
      if @contact.save
        redirect_to admin_contacts_path, notice: t("flash.contacts.created")
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @contact.update(contact_params)
        redirect_to admin_contacts_path, notice: t("flash.contacts.saved")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      return head :unprocessable_entity unless @contact.admin_only?

      @contact.destroy!
      redirect_to admin_contacts_path, notice: t("flash.contacts.deleted"), status: :see_other
    end

    def duplicates
      @pairs = Contact.duplicate_pairs
    end

    def merge
      keep = Contact.find(params[:keep_id])
      other = Contact.find(params[:other_id])
      # Das Fahrerprofil führt Name und E-Mail, deshalb bleibt dessen Kontakt.
      keep, other = other, keep if other.rider && !keep.rider
      keep.absorb!(other)
      redirect_to duplicates_admin_contacts_path, notice: t("flash.contacts.merged", name: keep.name), status: :see_other
    rescue Contact::MergeNotPossible
      redirect_to duplicates_admin_contacts_path, alert: t("flash.contacts.not_mergeable"), status: :see_other
    end

    def distinct
      ContactDistinctPair.mark!(Contact.find(params[:keep_id]), Contact.find(params[:other_id]))
      redirect_to duplicates_admin_contacts_path, notice: t("flash.contacts.marked_distinct"), status: :see_other
    end

    private
      def full_access? = current_user.can?(:riders) && current_user.can?(:helpers)
      helper_method :full_access?

      def require_full_access
        head :forbidden unless full_access?
      end

      def visible_contacts
        return Contact.all if full_access?
        return Contact.where(id: Rider.select(:contact_id)) if current_user.can?(:riders)

        Contact.where.not(id: Rider.where.not(contact_id: nil).where.not(contact_id: HelperContact.where.not(contact_id: nil).select(:contact_id)).select(:contact_id))
      end

      # Bearbeiten und Löschen hier nur für Kontakte ohne Profil; Profile pflegt man unter Fahrer bzw. Helfer.
      def set_contact
        @contact = visible_contacts.find(params[:id])
        head :forbidden unless @contact.admin_only? && current_user.can?(:helpers)
      end

      def contact_params
        params.expect(contact: %i[first_name last_name title email phone note])
      end

      def kind?(contact, kind)
        case kind
        when "riders" then contact.rider.present?
        when "helpers" then contact.helper_contact.present?
        when "both" then contact.rider.present? && contact.helper_contact.present?
        when "admin_only" then contact.admin_only?
        when "account" then contact.account.present?
        end
      end

      def searchable(contact)
        Contact.name_key([ contact.name, contact.title, contact.email, contact.helper_contact&.category, contact.phone ].compact.join(" ")).to_s
      end
  end
end
