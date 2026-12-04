module Router
  # Liste der WLAN-Zugänge für den Router vor Ort, der sie alle paar Minuten abholt.
  # Geschützt durch WIFI_SYNC_TOKEN (.env auf dem Server); ohne Token ist die Adresse aus.
  # Die Antwort enthält Passwörter im Klartext, weil RADIUS (PEAP) sie so braucht.
  class WifiAccountsController < ActionController::API
    MIN_TOKEN_LENGTH = 32

    before_action :require_token

    def index
      accounts = User.where.not(wifi_username: nil).order(:id).select(&:wifi?)
      response.headers["Cache-Control"] = "no-store"
      render json: { accounts: accounts.map { |user| { id: user.id, username: user.wifi_username, password: user.wifi_password } } }
    end

    private
      def require_token
        expected = ENV["WIFI_SYNC_TOKEN"].to_s
        return head :not_found if expected.length < MIN_TOKEN_LENGTH

        given = request.authorization.to_s.delete_prefix("Bearer ")
        head :unauthorized unless ActiveSupport::SecurityUtils.secure_compare(given, expected)
      end
  end
end
