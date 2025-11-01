require 'sidekiq/web'
require 'sidekiq-scheduler/web'
require 'sidekiq_unique_jobs/web'


Rails.application.routes.draw do

  # get 'cfab20caedde3b52a8faca446279b81027ebeb8482939248d135d264f41ca7e77aab21a4d952d59cfaecf828dc89660d424986a3c8514b57865a981caf42aa77/status' =>
  #  'status#status'

  # ActiveAdmin
  devise_for :admin_users, ActiveAdmin::Devise.config
  ActiveAdmin.routes(self)

  # SideKiq
  Sidekiq::Web.set :session_secret, Rails.application.secrets[:secret_key_base]
  authenticate :admin_user, lambda{ |u| u.super? } do
    mount Sidekiq::Web => '/admin/sidekiq'
  end

  # Root => /admin
  root :to => redirect('/admin')

  post 'admin_user_token' => 'admin_user_token#create'
  get 'admin/puma_stats/:instance' => 'puma_stats#show', constraints: { instance: /[^\/]+/ }
  get 'admin/puma_stats' => 'puma_stats#index'

  get 'admin_user/fast_load_status' => 'admin_user#fast_load_status'
  post 'admin_user/toggle_fast_load' => 'admin_user#toggle_fast_load'
  get 'admin_user/role' => 'admin_user#get_user_role'
end
