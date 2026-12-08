#Journal::Engine.routes.draw do
#
#  constraints(Weby::Subdomain) do
#
#    get 'admin' => 'admin/news#index'
#    namespace :admin do
#      resources :news do
#        member do
#          put :toggle, :recover
#        end
#        collection do
#          get :recycle_bin, :fronts
#        end
#      end
#    end
#
#    resources :news, only: [:show, :index]
#  end
#
#  root to: 'news#index'
#
#end
module Journal
  module Routes
    def self.load(*args)
      Proc.new do
        namespace :admin, module: 'journal/admin' do
          get :journal, to: 'news#index'
          resources :news do
            member do
              put :toggle
              put :recover
              put :unshare
              get :newsletter
              get :share
              post :newsletter_histories
              put :toggle_publish
              patch :toggle_publish
            end
            collection do
              get :recycle_bin
              get :fronts
              delete :empty_bin
              delete :destroy_many
              post :sort
              post :update_draft
              post :cancel
              post :restore_draft
              patch :update_draft
            end
          end
          resources :newsletter_histories, only: [:index] do
            collection do
              get :pdf
              get :csv
            end
          end
          resources :newsletters, only: [:index, :destroy] do
            collection do
              delete :destroy_many
            end
          end
        end
        resources :news, module: :journal, path: 'n', only: [:show], concerns: :slug_check do
          collection do
            post :sort
          end
        end
        get :news, to: 'journal/news#index', as: :news_index
        get '/feed' => 'journal/news#index', as: :site_feed,
            defaults: { format: 'rss', per_page: 10 }
        resources :newsletters, module: :journal, only: [:new, :create, :show]
      end
    end
  end
end
