Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # Accounts: sign-up, login and logout (docs/decision/auth.md).
  namespace :accounts do
    resource :session, only: %i[new create destroy]
    resource :registration, only: %i[new create]
    # The logged-in account's mock identity step and rights.
    resource :identity, only: %i[show update]
    resource :rights, only: :show
    resources :right_requests, only: :create
  end

  # Bidding milestone (#27–#37): every bidding page lives under /bidding or /admin/bidding.
  namespace :admin do
    # Right requests waiting for an admin's decision.
    namespace :accounts do
      resources :right_requests, only: :index do
        member do
          post :approve
          post :reject
        end
      end
    end

    namespace :bidding do
      resources :auctions, except: :destroy do
        member do
          post :schedule
          post :cancel
          get :results, to: "results#show"          # #36: ranking + approve (mockup A3)
          post :approve_results, to: "results#approve"
        end
        resources :lots, only: %i[create destroy] do
          post :disqualify, on: :member, to: "results#disqualify"
        end
        resources :invitations, only: :create do
          post :revoke, on: :member
        end
      end
      resources :orders, only: [] do
        post :mark_paid, on: :member, to: "results#mark_paid" # MOCK until payment records real payments
      end
    end
  end

  namespace :bidding do
    resources :auctions, only: %i[index show] do
      resource :registration, only: :create
    end
    resources :invitations, only: :index do
      post :accept, on: :member
    end
    resources :lots, only: :show do
      get :bids, on: :member, action: :history # English bid history (#34)
      get :result, on: :member, to: "results#show" # buyer's own result (#36, mockup B6)
      resources :bids, only: :create do
        post :review, on: :collection
      end
    end
    resources :bids, only: :index
    resources :orders, only: [] do
      post :decline, on: :member, to: "results#decline"
    end
  end

  get "payment", to: "payments#show"
  get "payment/quote", to: "payments#quote"
  post "payment/preview", to: "payments#preview"
  # MOCK QR payment (#55): in memory, no gateway; "simulate" stands in for the webhook.
  scope "payment/qr/:reference", controller: :payment_qrs, constraints: { reference: /QR[A-Z0-9]{10}/ } do
    get "", action: :show, as: :payment_qr
    get "status", action: :status, as: :payment_qr_status, defaults: { format: :json }
    post "simulate", action: :simulate, as: :payment_qr_simulate, defaults: { format: :json }
    post "renew", action: :renew, as: :payment_qr_renew
    get "receipt", action: :receipt, as: :payment_qr_receipt
  end

  # Selling: a seller's own items (docs/decision/product-onboarding.md). Admin review pages come
  # with foundation step 3.
  namespace :selling do
    root "items#index"
    resources :items, only: %i[new create edit update destroy] do
      post :resubmit, on: :member
    end
  end

  # Old onboarding pages (docs/decision/user-onboarding.md). They gate nothing: signed-in
  # non-admins in development and test, 404 on the live site.
  # The URL says "user-onboarding"; helpers stay onboarding_*.
  resource :onboarding, only: :show, path: "user-onboarding"
  namespace :onboarding, path: "user-onboarding" do
    resource :identity, only: %i[edit update]
    resource :employment, only: %i[edit update]
    resource :score, only: %i[show create]
    resource :confirmation, only: %i[show create]
  end

  root "home#index"
  get "catalog", to: "catalog#index", as: :catalog

  if Rails.env.development?
    get "catalog-preview", to: "catalog_previews#show"
  end
end
