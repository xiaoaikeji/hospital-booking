devise_for :admins, path: "admins", only: :sessions, controllers: { sessions: "admins/sessions" }

namespace :admins do
  root "dashboard#index"
  resources :posters, only: %i[index new create edit update destroy] do
    get :background, on: :member
  end
  resource :poster_code, only: :create
  resource :background_jobs, only: :show
  resource :account, only: %i[edit update]
  resources :plugins, only: :index
  resource :user_sharing, only: %i[edit update], controller: "user_sharing"
  resources :hospital_notices, except: %i[show destroy] do
    post :preview, on: :collection
    patch :enable, on: :member
    patch :disable, on: :member
  end
  resources :notifications, only: %i[index show] do
    post :retry_failed, on: :member
  end
  resources :template_messages, only: :index
  resources :reply_contents, only: :index
  resources :wechat_notifications, only: :index
  resources :official_account_menus, only: :index
  resources :official_account_fans, only: :index
  resources :channel_qrcodes, only: :index
  resource :mini_program_appearance, only: :show
  resources :page_links, only: %i[index new create edit update destroy] do
    patch :status, on: :member
    get :image, on: :member
  end
  resources :departments, only: %i[index show new create edit update] do
    patch :status, on: :member
    get :image, on: :member
  end
  resources :doctors, only: %i[index show new create edit update destroy] do
    post :export_schedule, on: :collection
    patch :weekly_schedule, on: :member, action: :update_weekly_schedule
    patch :status, on: :member
    get :image, on: :member
    resource :schedule, only: :show, controller: :doctor_schedules do
      get :clock
      patch :date_adjustment, action: :update_date_adjustment
      delete :date_adjustment, action: :revoke_date_adjustment, as: :revoke_date_adjustment
    end
  end
  resources :apps do
    patch "page_presentation", to: "mini_program_appearances#update", as: :page_presentation
    patch :disable, on: :member
    resource :template_message, only: %i[update destroy], controller: "template_messages"
    resources :reply_contents, only: %i[new create edit update] do
      post :media, on: :collection
      get :image, on: :collection
    end
    resource :reply_rules, only: %i[edit update]

    resources :channel_qrcodes, only: %i[new create show edit update]
    resources :fans, controller: "official_account_fans", only: :show do
      post :sync, on: :collection
    end
    resource :official_account_menu, only: [], controller: "official_account_menus" do
      post :publish
      post :pull
      post :media
      get :articles
      get :image
    end
    resources :plugins, only: %i[create update destroy], controller: "app_plugins" do
      post :verify, on: :member
    end
    resource :qrcode, only: :show, controller: "wechat_qrcodes" do
      post :refresh
    end
  end
  resources :administrators, only: %i[index new create edit update]
  resource :personal_appearance, only: %i[update destroy], controller: "personal_appearance"
  namespace :system_settings do
    resource :hospital, only: %i[edit update], controller: "hospital" do
      get :image
    end
    resource :appointment, only: %i[edit update], controller: "appointment"
    resource :wechat_pay, only: %i[edit update], controller: "wechat_pay"
    resource :map, only: %i[edit update], controller: "map"
    resource :storage, only: %i[edit update], controller: "storage"
    resource :wecom_notifications, only: %i[edit update], controller: "wecom_notifications"
    resource :appearance, only: %i[edit update], controller: "appearance"
  end
  # 兼容旧存储页的书签和已打开的表单。
  resource :system_settings, only: %i[edit update], controller: "system_settings/storage"
  get "payment_records", to: "financial_records#index", defaults: { kind: "payments" }
  get "refund_records", to: "financial_records#index", defaults: { kind: "refunds" }
  resources :reservation_statistics, only: :index
  resources :system_logs, only: :index
  resources :operation_logs, only: %i[index show]
  resources :reservations, only: %i[index show destroy], param: :order_no, constraints: { order_no: /[0-9]{12}(?:[0-9]{8})?/ } do
    post :export, on: :collection
    member do
      patch :complete
      post :cancel_pending_payment
      post :return_booking
      post :refund_difference
      patch "refunds/:refund_record_id", action: :review_refund, as: :review_refund
      post "refunds/:refund_record_id/sync", action: :sync_refund, as: :sync_refund
    end
  end
  resources :reservation_previews, path: "components/reservations", only: %i[index show edit]
  resources :users, only: %i[index show]
  resources :components, only: :index
end
