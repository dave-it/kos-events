module Admin
  # Gemeinsame Grundlage der Verwaltung: nur für Team-Konten, mit breitem Layout.
  class BaseController < ApplicationController
    layout "admin"
    before_action :require_staff
  end
end
