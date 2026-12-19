Rails.application.routes.draw do
  mount API::V1::Base => "/api"
  ActiveAdmin.routes(self)
  get "up" => "rails/health#show", as: :rails_health_check
  root to: redirect("/admin")
end
