Rails.application.routes.draw do
  mount Rswag::Ui::Engine => '/api-docs'
  mount Rswag::Api::Engine => '/api-docs'
  constraints(Weby::Subdomain) do

    concern :slug_check do
      collection do
        get :check_slug
      end
    end

    get '/' => 'sites#show', as: :site
    get '/admin' => 'sites#admin', as: :site_admin
    get '/admin/edit' => 'sites#edit', as: :edit_site_admin
    get '/map' => 'sites/pages#sitemap', as: :sitemap_site_pages
    patch '/admin/edit' => 'sites#update', as: :update_site_admin
    delete '/admin/subsites/:id' => 'sites#destroy_subsite', as: :destroy_subsite_admin
    patch '/admin/subsites/:id' => 'sites#update_subsite', as: :update_subsite_admin

    resources :pages, as: :site_pages, controller: 'sites/pages', path: 'p', only: [:show], concerns: :slug_check
    get '/fp', to: 'sites/pages#frame'
    get :pages, to: 'sites/pages#index', as: :site_pages
    get '/search', to: 'sites/searches#index', as: :searches
    get 'sitemap.xml' => 'sites#sitemap'

    #old routes
    get 'pages/:id(-:title)' => 'sites/pages#redirect', constraints: {id: /\d+/}

    resources :components,
              as: :site_components,
              controller: 'sites/components',
              only: [:show]

    post 'count/:model/:id' => 'application#count_click', as: :count_click

    namespace :admin, module: 'sites/admin', as: :site_admin do

      # route to paginate
      get 'repositories/page/:page' => 'repositories#index'
      get 'pages/page/:page' => 'pages#index'

      get 'stats' => 'statistics#index'
      get 'backups' => 'backups#index'
      get 'generate' => 'backups#generate'
      post 'import' => 'backups#import'
      get 'journal', to: redirect('/admin/news')

      resources :activity_records, only: [:index, :show]
      resources :extensions
      resources :menus do
        member do
          get :preview
        end
        collection do
          post :change_order
        end
        resources :menu_items, controller: 'menus/menu_items' do
          member do
            put :toggle
            patch :rename
          end
          collection do
            post :change_order
            post :change_menu
            delete :destroy_many
          end
        end
      end
      resources :pages do
        member do
          put :toggle
          put :recover
        end
        collection do
          get :recycle_bin
          get "template/:template", action: :template
          delete :empty_bin
          delete :destroy_many
        end
      end
      resources :uploads, only: [] do
        collection do
          post :presign
          post :complete
          post :multipart_init
          post :multipart_complete
        end
      end
      resources :repositories do
        member do
          get :crop
          put :recover
        end
        collection do
          get :recycle_bin
          delete :empty_bin
          delete :destroy_many
        end
      end
      resources :roles, except: [:show] do
        collection do
          put :index
        end
      end
      resources :skins do
        member do
          post :apply
          get :preview
          post :add_custom_color
          delete :remove_custom_color
        end
        resources :components do
          member do
            put :toggle
            post :clone
          end
          collection do
            post :sort
            delete :destroy_many
          end
        end
        resources :styles do
          member do
            put :toggle
            put :copy
            put :follow
            put :unfollow
          end
          collection do
            post :sort
            delete :destroy_many
          end
        end
      end
      resources :users, only: [] do
        collection do
          get :manage_roles
          get :search
          post :change_roles
          post :create_local_admin_role
          post :set_preferences #create_subsite_local_admin
          delete :destroy_local_admin_role
        end
      end
      resources :layouts, only: [] do
        collection do
          get :settings
          patch :settings, action: "update_settings"
        end
      end
    end

    namespace :admin, module: 'journal/admin', as: :site_admin do
      patch 'news/:id/toggle_publish', to: 'news#toggle_publish', as: :toggle_publish_news
      get 'news', to: 'news#index', as: :news_index
    end

    #Extension from core - routes # TODO maybe spread the routes into extensions folder
    namespace :admin, module: 'sites/admin', as: :site_admin do
      get 'gallery', to: 'albums#index'
      resources :albums do
        resources :album_photos, only: [:create, :update, :destroy] do
          collection do
            post :sort
          end
        end
        member do
          put :toggle
        end
        collection do
          delete :destroy_many
        end
      end
      resources :album_tags do
        collection do
          delete :destroy_many
        end
      end
      resources :apis, only: [:index] do
        collection do
          post :create_app, path: 'apps'
          patch 'apps/:app_id', to: 'apis#update_app', as: :update_app
          put 'apps/:app_id/toggle', to: 'apis#toggle_app', as: :toggle_app
          post 'apps/:app_id/regenerate_token', to: 'apis#regenerate_app_token', as: :regenerate_app_token
          delete 'apps/:app_id', to: 'apis#destroy_app', as: :destroy_app
        end
      end
      resources :short_urls, except: [:show] do
        member do
          put :toggle
        end
        collection do
          delete :destroy_many
          post :quick_create
        end
      end
    end

    # API no contexto do site interno (/api/v1/:site_id/...)
    namespace :api, defaults: { format: :json } do
      namespace :v1 do
        scope ':site_id', constraints: { site_id: /\d+/ } do
          resources :pages, only: [:index, :show, :create, :update]
          resources :news, only: [:index, :show, :create, :update]
          resources :events, only: [:index, :show, :create, :update]
          resources :banners, only: [:index, :show, :create, :update]
          resources :menus, only: [:index]
          get 'menu_items/:id', to: 'menu_items#index', as: :menu_items_by_menu
          resources :menu_items, only: [:create, :update]
        end
      end
    end

    namespace :site, module: 'sites', path: '' do
      post 'r/shorten', to: 'short_urls#shorten', as: :shorten_url
      get 'r/:code', to: 'short_urls#redirect', as: :short_url_redirect
      resources :albums, path: 'a', only: [:show], concerns: :slug_check do
        resources :album_photos, only: [:show] do
          member do
            get :download
            post :register_view
          end
        end
        member do
          get :generate
          post :generate
          post :prepare_download
          get :download_status
        end
      end
      get :albums, to: 'albums#index'
    end

    Weby.extensions.each do |name, extension|
      if !extension.settings.include?(:from_core)
        constraints(extension) do
          require "#{name.to_s}/routes"
          instance_eval &("#{name.to_s.classify}::Routes".constantize.load)
        end
      end
    end
  end

  root to: 'sites#index'

  constraints(Weby::GlobalDomain) do
    # route to paginate
    get 'sites/page/:page' => 'sites#index', as: :sites

    get '/admin' => 'application#admin'

    namespace :admin do
      get 'pages', to: redirect { |_, _| site = Site.active.first; site ? "/admin/sites/#{site.id}/edit#tab-pages" : "/admin/sites" }
      get 'journal', to: redirect { |_, _| site = Site.active.first; site ? "/admin/sites/#{site.id}/edit" : "/admin/sites" }
      get 'news', to: redirect { |_, _| site = Site.active.first; site ? "/admin/sites/#{site.id}/edit" : "/admin/sites" }
      match 'settings' => 'settings#index', via: [:get, :put]
      resources :users do
        collection do
          get :manage_roles
          get :search
          post :change_roles
        end
        member do
          put :toggle
          put :set_admin
        end
      end
      resources :apps
      resources :apis, only: [:index] do
        collection do
          post :create_app, path: 'apps'
          patch 'apps/:app_id', to: 'apis#update_app', as: :update_app
          put 'apps/:app_id/toggle', to: 'apis#toggle_app', as: :toggle_app
          post 'apps/:app_id/regenerate_token', to: 'apis#regenerate_app_token', as: :regenerate_app_token
          delete 'apps/:app_id', to: 'apis#destroy_app', as: :destroy_app
        end
      end
      resources :roles, except: :show do
        collection do
          put :index
          post :sort
        end
      end
      resources :sites, except: [:show] do
        member do
          put :toggle
          post :reindex
        end
      end
      resources :groupings, except: [:show]
      resources :notifications
      resources :activity_records, only: [:index, :show, :destroy]
      resources :error_logs, only: [:index, :show, :destroy] do
        collection do
          delete :clear_old
        end
      end
      resources :media_governance, only: [:index] do
        collection do
          post :purge_expired_trash
          post :backfill_shrine
        end
      end

      get 'stats' => 'statistics#index'

      # route to paginate
      get 'users/page/:page' => 'users#index'
      get 'sites/page/:page' => 'sites#index'
    end

    # API
    namespace :api, defaults: {format: :json} do
      namespace :v1 do
        get '/' => 'base#root'
        resources :sites, only: [:index, :create, :show, :update, :destroy]
        resources :locales, only: [:index]
        resources :themes, only: [:index]
        resources :groupings, only: [:index]
        resources :menus, only: [:index]
        resources :menu_items, only: [:index, :create, :update]
        resources :pages, only: [:index, :create, :update, :show]
        resources :components, only: [:index, :update]
        get '/users/find' => 'users#find', as: :find_user
      end
      get '/' => 'api#root'
      match '*query' => 'api#not_found', via: :all
    end
  end

  # routes to profiles
  resources :profiles, only: [:show, :edit, :update], constraints: {id: /[^\/]+/} do
    member do
      get :history
    end
  end

  resources :notifications, only: [:index, :show] do
    collection do
      post :mark_as_read
    end
  end

  # defaults devise routes
  devise_for :users,
    path: '/',
    skip: [:sessions, :registrations, :passwords],
    controllers: { omniauth_callbacks: 'omniauth_callbacks' }

  # customize devise routes
  devise_scope :user do
    # routes to session
    match 'logout' => 'sessions#destroy', via: [:get, :delete]
    get 'login'   => 'sessions#new'
    post 'login'   => 'sessions#create'
    post 'link_user' => 'sessions#link_user'
    get 'new_user' => 'sessions#new_user'
    get 'shib_login/:hash' => 'sessions#shib_login', as: :shib_login

    # routes to register
    get 'signup'  => 'devise/registrations#new'
    post 'signup'  => 'registrations#create'

    # routes to password
    get 'forgot_password' => 'devise/passwords#new'
    post 'forgot_password' => 'passwords#create'
    get 'reset_password'  => 'devise/passwords#edit'
    put 'reset_password'  => 'devise/passwords#update'
  end

  match 'simple_captcha' => 'simple_captcha#show', via: [:get, :head]

  namespace :admin do
    resources :users do
      member do
        delete 'destroy_auth_source/:auth_source_id', to: 'users#destroy_auth_source', as: 'destroy_auth_source'
      end
    end
  end
  get 'help' => 'help#index', as: :help_center
  get 'help/context' => 'help#context', as: :help_center_context
  get 'ajuda' => redirect('/help')
  get 'robots.txt' => 'sites#robots', format: 'txt'
  get '*not_found' => 'application#render_404'
end
