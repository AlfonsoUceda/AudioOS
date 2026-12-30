Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # Serves files from the Disk service in development and test. The key is signed and expires.
  get "/rails/active_storage/disk/:encoded_key/*filename" => "active_storage/disk#show", as: :rails_disk_service

  namespace :api do
    namespace :v1 do
      resources :providers, only: :index
      resources :effects, only: :index
      resources :agent_models, only: :index
      resources :workflow_operations, only: :index

      resources :workspaces, only: %i[index show create update] do
        resources :speakers, only: %i[index create]
        resources :projects, only: %i[index create]
        resources :assets, only: :create
        resources :pronunciations, only: %i[index create]
        resources :voice_previews, only: :create
        resources :workflows, only: %i[index create]
        resources :approvals, only: :index
        resources :memberships, only: :index
        resources :invitations, only: %i[index create]
        resources :api_keys, only: %i[index create]
        resources :webhooks, only: %i[index create]
        resource :usage, only: :show, controller: "usage"
      end

      resources :memberships, only: %i[update destroy]
      resources :api_keys, only: :destroy
      resources :webhooks, only: %i[show update destroy] do
        member { post :test }
        resources :deliveries, only: :index, controller: "webhook_deliveries"
      end
      resources :webhook_deliveries, only: [] do
        member { post :retry }
      end
      resources :invitations, only: :destroy do
        collection do
          post :lookup
          post :accept
        end
      end

      resources :pronunciations, only: %i[update destroy]
      resources :voice_previews, only: :show

      resources :speakers, only: :show do
        resources :voices, only: :update, controller: "speaker_voices", param: :provider
      end

      resources :projects, only: %i[show update] do
        resources :tracks, only: :create
        resources :renders, only: %i[index create]
        resources :agent_sessions, only: %i[index create]
        resources :workflow_runs, only: %i[index create]
        resources :revisions, only: %i[index show], param: :number do
          member { post :restore }
          collection { get :compare }
        end
      end

      resources :workflows, only: %i[show update destroy]
      resources :workflow_runs, only: :show do
        member do
          post :retry
          post :cancel
        end
      end
      resources :approvals, only: [] do
        member do
          post :approve
          post :reject
        end
      end

      resources :tracks, only: %i[update destroy] do
        member { post :move }
        resources :segments, only: :create
        post :script, to: "segments#add_script"
        put :effects, to: "effects#update_track"
      end

      resources :segments, only: %i[show update destroy] do
        member { post :move }
        resources :generations, only: %i[index create]
        put :effects, to: "effects#update"
      end

      resources :generations, only: :show do
        member { post :select }
      end
      resources :renders, only: :show do
        member { get "subtitles.:format", action: :subtitles, format: /srt|vtt/, as: :subtitles }
      end

      resources :agent_sessions, only: :show do
        member do
          post :approve
          post :reject
        end
      end

      resources :assets, only: :show do
        member { get :download }
      end
    end
  end

  # The studio has its own router, so any other page address leads to it.
  root "studio#show"
  get "*path", to: "studio#show", constraints: ->(request) { !request.path.start_with?("/api/", "/rails/", "/assets/") }
end
