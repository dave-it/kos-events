module Admin
  # Alle Konten mit App-Zugang (Team, Fahrer, Helfer, Besucher) mit letzter Anmeldung und Push.
  # Fahrer werden weiter über die Fahrerliste eingeladen. Nur Admins vergeben Zugänge und Rechte.
  class UsersController < BaseController
    require_permission :helpers, :riders, only: :index
    require_permission :helpers, only: %i[new create]
    require_permission :helpers, :riders, only: :destroy
    require_permission :riders, only: :approve
    before_action :require_staff, only: %i[edit update trainer] # Team-Rollen und Rechte vergibt nur ein Admin
    before_action :set_user, only: %i[edit update]

    INVITABLE_ROLES = %w[staff subadmin helper visitor].freeze
    TEAM_ROLES = %w[staff subadmin].freeze

    ROLE_ORDER = %w[staff subadmin rider helper visitor].freeze

    def index
      @q = params[:q].to_s.strip
      @role = params[:role].presence_in(visible_roles)
      all = User.where(role: visible_roles).includes(:push_subscriptions, :rider, :children, :helper_contact).to_a
      @counts = all.map(&:role).tally
      @total = all.size
      users = @role ? all.select { |u| u.role == @role } : all
      users = users.select { |u| "#{u.full_name} #{u.email_address}".downcase.include?(@q.downcase) } if @q.present?
      @users = users.sort_by { |u| [ ROLE_ORDER.index(u.role), u.full_name.downcase ] }
      @invitations = Invitation.pending.where(role: @role || visible_roles).includes(:rider).order(created_at: :desc)
    end

    # Selbst registriertes Konto freischalten: danach Chat und Infos.
    def approve
      user = User.where(approval_pending: true).find(params[:id])
      user.update!(approval_pending: false)
      redirect_to admin_users_path, notice: t("flash.users.approved", email: user.email_address)
    end

    # Haken "Trainer": darf im Kalender Trainingstermine eintragen.
    def trainer
      user = User.find(params[:id])
      user.update!(trainer: !user.trainer?)
      redirect_to admin_users_path, notice: t(user.trainer? ? "flash.users.trainer_on" : "flash.users.trainer_off", email: user.email_address)
    end

    def new
      # Einladungen gehen standardmäßig auf Englisch hinaus, unabhängig von der Sprache des Teams.
      @invitation = Invitation.new(role: "visitor", locale: "en", permissions: User::SUBADMIN_DEFAULTS)
    end

    def create
      @invitation = Invitation.new(invitation_params.merge(invited_by: current_user))
      @invitation.permissions = [] unless current_user.staff_role? && @invitation.role == "subadmin"
      @invitation.permissions = @invitation.permissions & User::PERMISSIONS
      if !TEAM_ROLES.include?(@invitation.role) && !Rails.configuration.x.login_open
        redirect_to admin_users_path, alert: t("flash.riders.login_closed")
      elsif manageable_roles.include?(@invitation.role) && @invitation.save
        InvitationMailer.invite(@invitation).deliver_later
        # Der Link wird dem Team angezeigt, damit er auch ohne Mailversand weitergegeben werden kann.
        flash[:invite_url] = invitation_url(token: @invitation.token)
        redirect_to admin_users_path, notice: t("flash.users.invited", email: @invitation.email)
      else
        @invitation.errors.add(:role, :inclusion) unless manageable_roles.include?(@invitation.role)
        render :new, status: :unprocessable_entity
      end
    end

    # Rolle (Admin oder Subadmin) und Rechte eines Team-Kontos ändern.
    def edit
    end

    def update
      attributes = params.expect(user: [ :role, { permissions: [] } ])
      role = attributes[:role].presence || @user.role
      if @user == current_user && role != @user.role
        return redirect_to edit_admin_user_path(@user), alert: t("flash.users.cannot_change_own_role")
      end
      return head :unprocessable_entity unless TEAM_ROLES.include?(role)

      @user.role = role
      @user.permissions = role == "subadmin" ? Array(attributes[:permissions]) : []
      if @user.save
        redirect_to admin_users_path, notice: t("flash.users.permissions_saved", email: @user.email_address)
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      user = User.where(role: removable_roles).find(params[:id])
      if user == current_user
        redirect_to admin_users_path, alert: t("flash.users.cannot_revoke_self")
      else
        user.destroy!
        redirect_to admin_users_path, notice: t("flash.users.revoked", email: user.email_address)
      end
    end

    private
      # Admins verwalten alle Zugänge, Subadmins (mit dem Recht "Helfer") nur Helfer und Besucher.
      def manageable_roles = current_user.staff_role? ? INVITABLE_ROLES : %w[helper visitor]
      helper_method :manageable_roles

      # Welche Konten in der Liste stehen: Admins alle, Subadmins je nach Recht (Helfer, Fahrer).
      def visible_roles
        return ROLE_ORDER if current_user.staff_role?

        [ ("rider" if current_user.can?(:riders)), *(%w[helper visitor] if current_user.can?(:helpers)) ].compact
      end

      # Zugang entziehen: Admins jedes Konto, Subadmins nur Helfer und Besucher.
      def removable_roles
        return ROLE_ORDER if current_user.staff_role?

        current_user.can?(:helpers) ? %w[helper visitor] : []
      end
      helper_method :visible_roles, :removable_roles

      def set_user = @user = User.where(role: TEAM_ROLES).find(params[:id])

      def invitation_params
        params.expect(invitation: [ :email, :role, :locale, { chat_room_ids: [], permissions: [] } ])
      end
  end
end
