Rails.application.routes.draw do
  resource :session
  patch "locale/:locale" => "locales#update", as: :locale
  resources :passwords, param: :token

  # Offene Registrierung: Adresse angeben, Link aus der E-Mail bestätigen
  get "registrieren" => "signups#new", as: :new_signup
  post "registrieren" => "signups#create", as: :signup
  get "registrieren/:token" => "signups#show", as: :confirm_signup
  patch "registrieren/:token" => "signups#update"

  # Öffentlich: Events und Ergebnisse
  resources :events, only: %i[index show]

  # Einladungen (öffentlich, per Token)
  resources :invitations, param: :token, only: %i[show update]

  # Fahrerlager (Fahrer): Start und Profil
  resource :hub, controller: "hub", only: %i[show edit update] do
    get :profile
  end

  resources :children, path: "hub/kinder", only: %i[new create]

  # Verzichtserklärung (Waiver): Vorlage laden, unterschrieben hochladen
  get "waivers/:event_id" => "waivers#show", as: :waiver
  post "waivers/:event_id" => "waivers#create"
  get "waivers/:event_id/template" => "waivers#template", as: :waiver_template
  get "waivers/:event_id/file" => "waivers#file", as: :waiver_file

  # Öffentlicher Trainingskalender; Trainer und Team tragen dort Termine ein
  get "training/kalender" => "training_calendar#show", as: :training_calendar
  get "training/kalender/anmelden" => "training_calendar#sign_in", as: :training_calendar_sign_in
  resources :calendar_sessions, path: "training/kalender/termine", only: %i[new create show edit update] do
    patch :cancel, on: :member
  end

  # Training auf der Strecke: Termine ansehen, anmelden, abmelden (/training ist die öffentliche Infoseite)
  # Trainingskarten kaufen (Stripe Checkout) und Meldungen von Stripe
  resources :training_passes, path: "hub/karten", only: %i[new create] do
    get :success, on: :collection
  end
  post "stripe/webhook" => "stripe_webhooks#create"

  resources :trainings, path: "hub/training", only: :index do
    resource :booking, controller: "training_bookings", only: %i[create destroy]
  end

  # App-Bereich für Fahrer und Organisatoren: Infos & Fragen, Chat
  get "info" => "info#show", as: :info
  resources :chat_rooms, path: "chat", only: %i[index show] do
    patch :read, on: :member
    resources :messages, controller: "chat_messages", only: %i[create destroy]
    resource :members, controller: "chat_members", only: %i[show update]
    resources :invitations, controller: "chat_invitations", only: %i[create destroy]
    resources :team_contacts, controller: "chat_team_contacts", only: %i[create destroy] do
      post :invite, on: :member
    end
  end

  # Benachrichtigungen: Einstellungen und Push-Geräte
  resource :notification_settings, path: "notifications", only: %i[show update], controller: "notification_settings"
  resource :push_subscription, only: %i[create destroy] do
    post :test, on: :collection
  end

  # Kontaktliste der Helfer (Admins, Subadmins mit Helfer-Recht, Teamleiter)
  resources :helper_contacts, path: "helfer-kontakte" do
    member do
      post :invite
      patch :assign
      patch "unassign/:assignment_id", action: :unassign, as: :unassign
    end
  end

  # Eigener Zugang zum Athleten-WLAN
  resource :wifi, path: "wlan", only: :show, controller: "wifi"

  # Der Router vor Ort holt hier die WLAN-Zugänge ab (nur mit Token)
  get "router/wlan" => "router/wifi_accounts#index", as: :router_wifi_accounts

  # Besucher und Helfer
  resource :guest, controller: "guest", only: :show, path: "gast"

  # Staff
  namespace :admin do
    resource :settings, only: %i[show update]
    resources :trainings, only: %i[index new create show edit update] do
      patch :cancel, on: :member
      resources :bookings, controller: "training_bookings", only: :destroy
    end
    resources :email_logs, only: :index
    resources :contacts, except: :show do
      collection do
        get :duplicates
        post :merge
        post :distinct
      end
    end
    resources :chat_rooms, except: :show
    resources :users, only: %i[index new create edit update destroy] do
      patch :trainer, on: :member
      patch :approve, on: :member
      resource :wifi_access, path: "wlan", only: %i[show create destroy]
    end
    resources :riders, only: %i[index show new create update] do
      post :invite, on: :member
    end
    resources :pages, except: :show
    resources :helper_positions, except: :show
    resources :inventory_items, path: "inventar", only: %i[index create update destroy]
    resources :events do
      resource :helper_plan, only: :show do
        post :generate
      end
      resources :helper_assignments, only: %i[create update destroy]
      resource :atsx_sync, only: :create
      resource :qualification_sheet, only: :show
      resources :waivers, only: %i[index show] do
        member do
          get :file
          patch :confirm
          patch :reject
        end
      end
      resources :categories, only: %i[create destroy]
      resources :registrations, only: %i[create update destroy] do
        patch :check_in, on: :member
        patch :toggle, on: :member
        post :check_in_all, on: :collection
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check

  get "start" => "home#index", as: :start

  # Installierbare App (PWA)
  get "launch" => "home#launch", as: :launch
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
  root "pages#home"

  # Redaktionelle Seiten: /training, /preise, ... (nur für vorhandene, veröffentlichte Seiten)
  get ":slug", to: "content_pages#show", as: :content_page,
      constraints: ->(request) { Page.published.exists?(slug: request.path_parameters[:slug]) }

  # Alles Übrige: Adressen der alten Webseite weiterleiten, sonst "Umbau"-Seite (404).
  # Muss die letzte Route bleiben.
  get "*path" => "fallback#show",
      constraints: ->(request) { request.format.html? && !request.path.start_with?("/rails/", "/cable", "/assets/") }
end
