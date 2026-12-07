namespace :api do
  post "wechat/pay/:version/:config_ref/:kind", to: "wechat_payment_notifications#create", as: :wechat_payment_notification,
    constraints: { version: /v[23]/, config_ref: /[a-f0-9]{64}/, kind: /payment|refund/ }, format: false
  get "wechat/official_accounts/:appid/messages", to: "wechat_official_account_messages#verify", as: :wechat_official_account_messages
  post "wechat/official_accounts/:appid/messages", to: "wechat_official_account_messages#create"
  get "apps/:provider/:appid/configuration", to: "app_configurations#show", as: :app_configuration
  get "apps/:provider/:appid/configuration/images/:id/:key", to: "app_configurations#image",
    as: :app_configuration_image, constraints: { id: /\d+/, key: /[\w.]+/ }, format: false
  get "apps/:provider/:appid/configuration/hospital/image/:key", to: "app_configurations#hospital_image",
    as: :app_hospital_image, constraints: { key: /[\w.]+/ }, format: false
  get "apps/:provider/:appid/configuration/directory_images/:collection/:id/:key", to: "app_configurations#directory_image",
    as: :app_directory_image, constraints: { collection: /departments|doctors/, id: /\d+/, key: /[\w.]+/ }, format: false
  get "avatars/:signed_id", to: "user_avatars#show", as: :user_avatar, format: false

  scope "apps/wechat/:appid", module: :mini_program, as: :mini_program do
    resources :doctors, only: :index
    resource :session, only: %i[create destroy]
    resource :me, only: %i[show update], controller: :profiles
    resource :appointment_check, only: :show
    resources :appointments, only: %i[index show create], param: :order_no, constraints: { order_no: /[0-9]{12}(?:[0-9]{8})?/ } do
      get :reminder, on: :collection
      member do
        post :checkout, path: "payment"
        post :check_payment
        post :cancel
        post :return_booking
      end
    end
    resource :phone_binding, only: :create
    resources :entry_scenes, only: :create
    resources :patients, only: %i[index show update destroy]
  end
end
