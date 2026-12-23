Rails.application.routes.draw do
  
  get "auth/google_oauth2_callback"
  # Assignments routes - moved to organization namespace
  

  root "pages#home"
  get "healthcheck/index"
  get "/healthcheck", to: "healthcheck#index"
  get "/healthcheck/oauth", to: "healthcheck#oauth", as: :healthcheck_oauth
  get "/healthcheck/search", to: "healthcheck#search", as: :healthcheck_search
  get "/healthcheck/notification_api", to: "healthcheck#notification_api", as: :healthcheck_notification_api
  get "/healthcheck/giphy", to: "healthcheck#giphy", as: :healthcheck_giphy
  post "/healthcheck/test_notification_api", to: "healthcheck#test_notification_api"
  post "/healthcheck/test_giphy", to: "healthcheck#test_giphy"
  get "/healthcheck/async_jobs", to: "healthcheck#async_jobs", as: :healthcheck_async_jobs
  post "/healthcheck/test_async_job", to: "healthcheck#test_async_job", as: :healthcheck_test_async_job

  # Solid Queue jobs dashboard (admin / impersonation only; see config/initializers/mission_control.rb)
  mount MissionControl::Jobs::Engine, at: "/jobs"

  # OAuth debug route
  get "/auth/debug", to: "auth#oauth_debug"
  
  # OAuth routes
  get '/auth/:provider/callback', to: 'auth#google_oauth2_callback'
  get '/auth/failure', to: 'auth#failure'
  post '/auth/google_oauth2', to: redirect('/auth/google_oauth2')

  # Login page
  get '/login', to: 'auth#login', as: :login

  # Phone OTP login / registration (NotificationAPI SMS)
  resource :auth_phone_login, only: %i[new create], controller: 'auth/phone_logins', path: 'login/phone' do
    get :verify, action: :verify_form, as: :verify
    post :verify
  end
  resource :auth_phone_registration, only: %i[new create], controller: 'auth/phone_registrations', path: 'login/phone/register'

  # Person-scoped home (allowed without a CompanyTeammate)
  get '/me', to: 'me#show', as: :me

  # Public Feedback Request answers (Person auth only; outside org namespace)
  get '/f/:token', to: 'public_feedback_requests#show', as: :public_feedback_request
  post '/f/:token', to: 'public_feedback_requests#submit', as: :submit_public_feedback_request
  post '/f/:token/verify_start', to: 'public_feedback_requests#start_verification', as: :start_public_feedback_request_verification
  post '/f/:token/verify', to: 'public_feedback_requests#verify', as: :verify_public_feedback_request
    
  
  # Organization switcher
  get '/organizations/switch', to: 'organizations#switch_page', as: :switch_organizations
  
  # API routes
  namespace :api do
    post 'companies/teams', to: 'companies#teams'
    post 'feedback_requests/mint', to: 'feedback_request_mints#create'
  end

  # MCP OAuth 2.1 discovery (RFC 9728 / RFC 8414)
  get "/.well-known/oauth-protected-resource", to: "well_known#oauth_protected_resource"
  get "/.well-known/oauth-protected-resource/mcp", to: "well_known#oauth_protected_resource_mcp"
  get "/.well-known/oauth-authorization-server", to: "well_known#oauth_authorization_server"

  # MCP OAuth endpoints (authorization code + PKCE, DCR, token)
  namespace :oauth do
    namespace :mcp do
      get "authorize", to: "authorizations#new"
      post "authorize", to: "authorizations#create"
      post "token", to: "tokens#create"
      post "register", to: "registrations#create"
    end
  end

  # MCP (Model Context Protocol) — AgentTools over Streamable HTTP.
  match "/mcp", to: "mcp#handle", via: [:get, :post, :delete], as: :mcp
  
  # Integration routes
  namespace :integrations do
    resources :pendo_asana, only: [:index] do
      collection do
        post :test_pendo_connection
        post :test_asana_connection
        post :fetch_asana_projects
        post :sync_guides
      end
    end
    
  end
  
  # Slack OAuth callback (fixed URL for Slack org bot install)
  get 'slack/oauth/callback', to: 'organizations/slack/oauth#callback'

  # Slack search user OAuth callback (fixed URL for per-teammate search identity)
  get 'slack/search/oauth/callback', to: 'organizations/company_teammates/slack_search/oauth#callback', as: :slack_search_oauth_callback

  # Google Meet transcript OAuth callback (fixed URL for per-teammate Meet identity)
  get 'google_meet/oauth/callback', to: 'organizations/company_teammates/google_meet/oauth#callback', as: :google_meet_oauth_callback

  # Zoom transcript OAuth callback (fixed URL for per-teammate Zoom identity)
  get 'zoom/oauth/callback', to: 'organizations/company_teammates/zoom/oauth#callback', as: :zoom_oauth_callback

  # Asana OAuth callback (fixed URL for Asana)
  get 'asana/oauth/callback', to: 'organizations/company_teammates/asana/oauth#callback'

  # Jira Cloud OAuth callback (fixed URL for per-teammate Jira identity)
  get 'jira/oauth/callback', to: 'organizations/company_teammates/jira/oauth#callback', as: :jira_oauth_callback
  
  # Pingram (NotificationAPI) inbound SMS — configured as https://ourgruuv.com/sms-webhook
  post 'sms-webhook', to: 'sms_webhook#create'

  # Slack webhooks (support both /slack/interactions and /webhooks/slack/interactions)
  post 'slack/interactions', to: 'webhooks/slack#create'
  # Slack slash commands
  post 'slack/commands', to: 'webhooks/slack_commands#create'
  namespace :webhooks do
    post 'slack/interactions', to: 'slack#create'
    post 'slack/events', to: 'slack#event'
  end

  # Organizations routes
  resources :organizations do
    member do
      patch :switch
      post :follow
      delete :unfollow
      get :huddles_review
      post :refresh_slack_channels
      patch :update_huddle_review_channel
      post :trigger_weekly_notification
      get :dashboard
      get :my_teams
      get :celebrate_milestones
      post :refresh_slack_profiles
      get :pundit_healthcheck
      get :accountability_chart
      get :new_refresh_names
      get :new_refresh_slack
    end
    
    # Start Here (quick guide / landing; per-person layout, edited on this page)
    get 'start_here', to: 'organizations/start_here#show', as: :start_here
    post 'start_here/add_widget', to: 'organizations/start_here#add_widget', as: :start_here_add_widget
    post 'start_here/remove_widget', to: 'organizations/start_here#remove_widget', as: :start_here_remove_widget
    post 'start_here/reorder_widget', to: 'organizations/start_here#reorder_widget', as: :start_here_reorder_widget
    post 'start_here/apply_preset', to: 'organizations/start_here#apply_preset', as: :start_here_apply_preset
    post 'start_here/update_start_page', to: 'organizations/start_here#update_start_page', as: :start_here_update_start_page
    post 'start_here/update_vertical_nav_mode', to: 'organizations/start_here#update_vertical_nav_mode', as: :start_here_update_vertical_nav_mode
    post 'start_here/update_nav_layout', to: 'organizations/start_here#update_nav_layout', as: :start_here_update_nav_layout
    post 'start_here/widget_dashboards', to: 'organizations/start_here#widget_dashboards', as: :start_here_widget_dashboards

    # OG Academy (orientation lander / practice milestones — Beta)
    get 'og_academy', to: 'organizations/og_academy#show', as: :og_academy
    get 'og_academy/quick_start', to: 'organizations/og_academy#quick_start', as: :og_academy_quick_start
    get 'og_academy/milestones', to: 'organizations/og_academy#milestones', as: :og_academy_milestones
    post 'og_academy/update_start_page', to: 'organizations/og_academy#update_start_page', as: :og_academy_update_start_page

    get 'integrations', to: 'organizations/integrations#show', as: :integrations
    get 'value', to: 'organizations/value_billing#show', as: :value
    get 'value_billing', to: redirect { |path_params, _req|
      "/organizations/#{path_params[:organization_id]}/value"
    }
    resource :billing, only: [:show], controller: 'organizations/billing' do
      patch :update_cadence
      post :backfill_snapshots
    end
    resources :billing_invoices, only: [:show], controller: 'organizations/billing_invoices' do
      get "upcoming/:due_on", on: :collection, action: :upcoming, as: :upcoming,
          constraints: { due_on: /\d{4}-\d{2}-\d{2}/ }
      post :stub_pay, on: :member
      patch :update_status, on: :member
    end

    # Get Shit Done Dashboard
    resource :get_shit_done, only: [:show], controller: 'organizations/get_shit_done' do
      get :something_interesting
    end

    # OG Health (canonical; formerly Protect Flow) — weekly focus across health signals
    resource :og_health, only: [:show], controller: 'organizations/protect_flow' do
      post :nudge, on: :member
    end
    resource :og_health_nudge_consult, only: [:create], controller: 'organizations/protect_flow_nudge_consults' do
      get :status, on: :member
    end
    resource :health_nudge_consult, only: [:create], controller: 'organizations/health_nudge_consults' do
      get :status, on: :member
    end

    # Legacy Protect Flow URLs → OG Health (bookmarks / old links)
    get 'protect_flow', to: redirect { |path_params, req|
      query = req.query_string.present? ? "?#{req.query_string}" : ""
      "/organizations/#{path_params[:organization_id]}/og_health#{query}"
    }
    post 'protect_flow/nudge', to: 'organizations/protect_flow#nudge'
    post 'protect_flow_nudge_consult', to: 'organizations/protect_flow_nudge_consults#create'
    get 'protect_flow_nudge_consult/status', to: 'organizations/protect_flow_nudge_consults#status'

    # Org data integrity debug (employment managers)
    resource :debug, only: [:show], controller: 'organizations/debug' do
      post :set_employment_end_date
    end

    # PaperTrail version history for auditable records (authorization uses each record's show? policy)
    get 'paper_trail', to: 'organizations/paper_trail#show', as: :paper_trail

    # Shared object view history (authorization uses each record's show? policy)
    get 'view_history', to: 'organizations/view_histories#show', as: :view_history
    get 'view_history/not_current', to: 'organizations/view_histories#not_current', as: :view_history_not_current

    # Observable Moments
    resources :observable_moments, only: [], module: :organizations do
      collection do
        patch :ignore_all
      end
      member do
        post :create_observation
        get :reassign
        patch :reassign
        patch :ignore
      end
    end

    
    resources :employees, only: [:index, :new, :create], controller: 'organizations/employees' do
      collection do
        get :new_employee
        post :create_employee
        post :resolve_employee_email_conflict
        get :customize_view
        patch :update_view
      end
      member do
        get :audit
        patch :acknowledge_snapshots
        patch :update_start_page
        post :copy_start_page_configuration
      end
    end

    resources :eligibility_requirements, module: :organizations, only: [:index, :show] do
      member do
        post 'position_change_eligibility/run',
             to: 'position_change_eligibilities#run',
             as: :run_position_change_eligibility
        get 'position_change_eligibility/status',
            to: 'position_change_eligibilities#status',
            as: :position_change_eligibility_status
      end
    end
    resource :position_comparison, module: :organizations, only: [:show]

    resources :position_suggestions, module: :organizations, only: [:index, :show, :create] do
      collection do
        get :closed
      end
      member do
        post :join
        patch :update_participation
        patch :close
        post :create_comment
        patch :upsert_milestone
        patch :upsert_assignment_draft
        patch :upsert_assignment_link
        patch :accept_milestone
        patch :reject_milestone
      end
    end

    resource :position_eligibility_defaults, only: [:show], module: :organizations, controller: 'position_eligibility_defaults' do
      get 'minors/:minor/edit', action: :edit_minor, as: :edit_minor
      patch 'minors/:minor', action: :update_minor, as: :update_minor
    end
    
    # Teammate Milestones
    resources :teammate_milestones, module: :organizations, only: [:new, :create, :show] do
      member do
        patch :publish
        patch :unpublish
        patch :publish_to_public_profile
        patch :unpublish_from_public_profile
        get :certificate
        patch :save_certificate_style
        post :track_certificate_event
        post :notify_recipient
        patch :mark_told_in_person
        post :start_announcing_observation
        post :post_to_hall
      end
      collection do
        post :bulk_mark_told_in_person
        get :select_teammate
        get :select_ability
        get :customize_view
        patch :update_view
      end
    end

    # Legacy flat milestone award URLs → nested teammate/ability path
    get "milestone_awards/:id",
        to: "organizations/milestone_awards#legacy_redirect",
        as: :milestone_award

    get :check_ins, to: "organizations/check_ins#index"
    # Check-ins health dashboard
    get :check_ins_health, to: 'organizations/check_ins_health#index'
    get :expectations_compliance, to: 'organizations/expectations_compliance#index'
    get :check_ins_acknowledgement_nudges, to: 'organizations/check_ins_acknowledgement_nudges#index'
    post 'check_ins_acknowledgement_nudges/nudge', to: 'organizations/check_ins_acknowledgement_nudges#create'
    get :check_ins_health_by_manager, to: 'organizations/check_ins_health#by_manager'
    get :check_ins_health_export, to: 'organizations/check_ins_health#export'
    get :check_ins_health_employee_summary_export, to: 'organizations/check_ins_health#export_employee_summary'
    post :check_ins_health_refresh_all, to: 'organizations/check_ins_health#refresh_all', as: :check_ins_health_refresh_all
    get :check_ins_performance, to: "organizations/check_ins_performance#index"
    get :check_ins_performance_export, to: "organizations/check_ins_performance#export"
    resource :goal_impact_scanner,
             only: [:show],
             controller: "organizations/goal_impact_scanner"
    resource :inboxes,
             only: [:show],
             controller: "organizations/inboxes"
    resource :huddles,
             only: [:show],
             controller: "organizations/huddles"
    resource :kudos_points_center,
             only: [:show],
             controller: "organizations/kudos_points_center"
    resource :admin_directory,
             path: "admin",
             only: [:show],
             controller: "organizations/admin_directory"
    resource :maap_hub,
             path: "maap",
             only: [:show],
             controller: "organizations/maap_hub"
    resource :coach_inbox,
             only: [:show],
             controller: "organizations/coach_inbox"
    resource :maap_cleanup_inbox,
             only: [:show],
             controller: "organizations/maap_cleanup_inbox" do
      patch :acknowledge_required_assignments
    end
    resource :milestone_integrity_inbox,
             only: [:show],
             controller: "organizations/milestone_integrity_inbox"
    get "seat_suggestion",
        to: "organizations/seat_suggestions#show",
        as: :seat_suggestion
    resources :seat_suggestions,
              only: [:create],
              module: :organizations,
              controller: "seat_suggestions" do
      member do
        get :status
        post :confirm
        post :reply
      end
    end
    resources :maap_assignment_creates,
              controller: "organizations/maap_assignment_creates" do
      member do
        post :submit
        post :apply
        post :reject
        get :markdown
      end
      collection do
        post :upload_markdown
        get :markdown_template
      end
    end
    resources :maap_ability_creates,
              controller: "organizations/maap_ability_creates" do
      member do
        post :submit
        post :apply
        post :reject
        get :markdown
      end
      collection do
        post :upload_markdown
        get :markdown_template
      end
    end
    resources :maap_seat_creates,
              controller: "organizations/maap_seat_creates" do
      member do
        post :submit
        post :apply
        post :reject
        get :markdown
      end
      collection do
        post :upload_markdown
        get :markdown_template
      end
    end
    resources :maap_title_creates,
              only: %i[index show],
              controller: "organizations/maap_title_creates" do
      member do
        post :submit
        post :apply
        post :reject
      end
    end
    resources :maap_team_creates,
              only: [:show],
              controller: "organizations/maap_team_creates" do
      member do
        post :submit
        post :apply
        post :reject
      end
    end
    resources :maap_position_creates,
              only: %i[index show],
              controller: "organizations/maap_position_creates" do
      member do
        post :submit
        post :apply
        post :reject
      end
    end

    resource :talent_density,
             only: [:show, :update],
             controller: "organizations/talent_density" do
      get :visualization
      get :guidance_matrix
      get :assignment_rating_alignment
      get :filters
    end

    get :goals_health, to: 'organizations/goals_health#index'
    get :goals_health_export, to: 'organizations/goals_health#export'
    get :goals_health_employee_summary_export, to: 'organizations/goals_health#export_employee_summary'
    post :goals_health_refresh_all, to: 'organizations/goals_health#refresh_all', as: :goals_health_refresh_all
    post :goals_health_nudge, to: 'organizations/goals_health#nudge'
    get :teams_health, to: 'organizations/teams_health#index'
    get :teammates_health, to: 'organizations/teammates_health#index'
    post :check_ins_health_nudge, to: 'organizations/check_ins_health#nudge'
    post :milestones_health_nudge, to: 'organizations/milestones_health#nudge'
    post :observations_health_nudge, to: 'organizations/observations_health#nudge'
    get :milestones_health, to: 'organizations/milestones_health#index'
    get :milestones_health_employee_summary_export, to: 'organizations/milestones_health#export_employee_summary'
    post :milestones_health_refresh_all, to: 'organizations/milestones_health#refresh_all', as: :milestones_health_refresh_all
    get :observations_health, to: 'organizations/observations_health#index'
    get :observations_health_export, to: 'organizations/observations_health#export'
    get :observations_health_employee_summary_export, to: 'organizations/observations_health#export_employee_summary'
    post :observations_health_refresh_all, to: 'organizations/observations_health#refresh_all', as: :observations_health_refresh_all
    get :assignments_health, to: 'organizations/assignments_health#index'
    post :assignments_health_refresh, to: 'organizations/assignments_health#refresh', as: :assignments_health_refresh
    post :assignments_health_refresh_missing_and_stale,
         to: 'organizations/assignments_health#refresh_missing_and_stale',
         as: :assignments_health_refresh_missing_and_stale
    get :values_health, to: 'organizations/values_health#index'
    post :values_health_refresh, to: 'organizations/values_health#refresh', as: :values_health_refresh
    post :values_health_refresh_missing_and_stale,
         to: 'organizations/values_health#refresh_missing_and_stale',
         as: :values_health_refresh_missing_and_stale
    get :abilities_health, to: 'organizations/abilities_health#index'
    post :abilities_health_refresh, to: 'organizations/abilities_health#refresh', as: :abilities_health_refresh
    post :abilities_health_refresh_missing_and_stale,
         to: 'organizations/abilities_health#refresh_missing_and_stale',
         as: :abilities_health_refresh_missing_and_stale
    get :positions_health, to: 'organizations/positions_health#index'
    post :positions_health_refresh_all,
         to: 'organizations/positions_health#refresh_all',
         as: :positions_health_refresh_all
    get :seats_health, to: 'organizations/seats_health#index'
    get :departments_health, to: 'organizations/departments_health#index'
    post :departments_health_refresh_all,
         to: 'organizations/departments_health#refresh_all',
         as: :departments_health_refresh_all

    resource :assignment_survey,
             path: "assignment-experience-survey",
             controller: "organizations/assignment_surveys",
             only: [:show, :create, :update, :destroy] do
      get :results
      get :export
      get "teammates/:teammate_id/responses", action: :teammate_responses, as: :teammate_responses
    end

    # Employment management wizard
    resources :employment_management, only: [:index, :new, :create], controller: 'organizations/employment_management' do
      collection do
        get :potential_employees
      end
    end
    
    # Bulk sync events (consolidated for all upload and sync types)
    resources :bulk_sync_events, only: [:index, :show, :new, :create, :destroy] do
      collection do
        post :run_auto_refresh_slack
      end
      member do
        post :process_sync
        post :approve_abilities_hr_ability_group
        post :skip_abilities_hr_ability_group
        post :process_abilities_hr_associations
      end
    end
    
    # Bulk downloads
    resources :bulk_downloads, only: [:index, :show], module: :organizations do
      collection do
        get :download
      end
      member do
        get :download_file
      end
    end

    resources :possible_observation_consults, module: :organizations, only: %i[index new create show update] do
      collection do
        post :import_google_meet
        post :import_zoom
        get :slack_search_statuses
      end
      member do
        patch :confirm_teammates
        get :extraction_status
        get :first_pass_status
        post :extract
        post :re_extract
        post :create_draft_observations
        patch :save_labels
        get :download_prompt_debug
        patch :update_speaker_map
        post :rebuild_speaker_map
      end
    end

    resources :direct_reports_slack_ogo_consults, module: :organizations, only: %i[create]
    resource :slack_pogo_auto_refresh_hub, module: :organizations, only: %i[create destroy]

    # Legacy upload_events routes for backward compatibility
    resources :upload_events, only: [:index, :show, :new, :create, :destroy], controller: 'bulk_sync_events' do
      member do
        post :process_upload, to: 'bulk_sync_events#process_sync'
        post :approve_abilities_hr_ability_group, to: 'bulk_sync_events#approve_abilities_hr_ability_group'
        post :skip_abilities_hr_ability_group, to: 'bulk_sync_events#skip_abilities_hr_ability_group'
        post :process_abilities_hr_associations, to: 'bulk_sync_events#process_abilities_hr_associations'
      end
    end
    
    # Person access permissions within organization context
    resources :person_accesses, only: [:new, :create, :edit, :update, :destroy], controller: 'organizations/person_accesses'

    # Abilities management
    resources :abilities, module: :organizations do
      collection do
        get :customize_view
        patch :update_view
      end
      member do
        get 'maap_clarity', to: 'abilities/maap_clarity#show', as: :maap_clarity
        post 'maap_clarity/run', to: 'abilities/maap_clarity#run', as: :run_maap_clarity
        get 'maap_clarity/status', to: 'abilities/maap_clarity#status', as: :maap_clarity_status
        get :archive
        patch :execute_archive
        patch :restore
        get :choose_manage_goals
        get :manage_goals
        get :associate_existing_goals
        post :associate_existing_goals
        get :choose_clarity_document
        get :link_clarity_documents
        patch :link_clarity_documents
        get :quick_view
      end
      resource :assignment_milestones, only: [:show, :update], module: :abilities
      resource :maintainers, only: [:show, :update], module: :abilities
      resources :goal_associations, module: :abilities, only: [:create, :destroy]
      resources :maap_proposals, module: :abilities do
        member do
          post :submit
          post :apply
          post :reject
          get :markdown
        end
        collection do
          post :upload_markdown
          get :markdown_template
        end
      end
    end
    
    # Prompt Templates management
    resources :prompt_templates, module: :organizations, except: [:show] do
      resources :prompt_questions, module: :prompt_templates do
        member do
          patch :archive
          patch :unarchive
        end
      end
    end
    
    # Company preferences
    resource :company_preference, module: :organizations, only: [:edit, :update]
    
    # Prompts management
    resources :prompts, module: :organizations, constraints: { id: /[0-9]+/ }, except: [:new, :show] do
      collection do
        get :customize_view
        patch :update_view
        post :create
      end
      member do
        patch :close
        post :close_and_start_new
        get :manage_goals
        get :choose_manage_goals
        get :associate_existing_goals
        post :associate_existing_goals
      end
      resources :prompt_goals, module: :prompts, only: [:create, :destroy]
    end
    
    # Assignments management
    resources :assignments, module: :organizations do
      collection do
        get :customize_view
        patch :update_view
      end
      member do
        get 'maap_clarity', to: 'assignments/maap_clarity#show', as: :maap_clarity
        post 'maap_clarity/run', to: 'assignments/maap_clarity#run', as: :run_maap_clarity
        post 'maap_clarity/recommendations/accept', to: 'assignments/maap_clarity#accept_recommendation',
                                                     as: :accept_maap_clarity_recommendation
        get 'maap_clarity/status', to: 'assignments/maap_clarity#status', as: :maap_clarity_status
        get :archive
        patch :execute_archive
        patch :bulk_remove_from_positions
        patch :bulk_close_assignment_tenures
        patch :restore
        post :refresh_expectation_alignment_score
        get :choose_manage_goals
        get :manage_goals
        get :associate_existing_goals
        post :associate_existing_goals
        get :choose_clarity_document
        get :link_clarity_documents
        patch :link_clarity_documents
        get :quick_view
      end
      resource :ability_milestones, only: [:show, :update], module: :assignments
      resources :assignment_outcomes, only: [:edit, :update], module: :assignments
      resource :consumer_assignments, only: [:show, :update], module: :assignments
      resource :maintainers, only: [:show, :update], module: :assignments
      resources :goal_associations, module: :assignments, only: [:create, :destroy]
      resources :maap_proposals, module: :assignments do
        member do
          post :submit
          post :apply
          post :reject
          get :markdown
        end
        collection do
          post :upload_markdown
          get :markdown_template
        end
      end
      resource :cytoscape_graph_layout,
               only: %i[show update destroy],
               controller: "cytoscape_graph_layouts",
               defaults: { graph_kind: "accountability_flow" }
    end

    resource :full_network_cytoscape_graph_layout,
             only: %i[show update destroy],
             module: :organizations,
             controller: "cytoscape_graph_layouts",
             defaults: { graph_kind: "full_network" }

    resource :title_paths_cytoscape_graph_layout,
             only: %i[show update destroy],
             module: :organizations,
             controller: "cytoscape_graph_layouts",
             defaults: { graph_kind: "title_paths" }

    # Assignment Flows (ordered lists of assignments)
    resources :assignment_flows, module: :organizations, only: [:index, :show, :new, :create, :edit, :update, :destroy] do
      collection do
        get :full_network_graph
      end
    end
    
    # Comments management
    resources :comments, module: :organizations, only: [:index, :show, :create, :update, :destroy] do
      member do
        patch :resolve
        patch :unresolve
      end
    end
    
    # Company teammates management
    resources :company_teammates, module: :organizations, only: [:show, :update] do
      member do
        get :about_me
        get :complete_picture
        get :internal
        get :choose_clarity_document
        get :link_clarity_documents
        patch :link_clarity_documents
        post :accept_feedback_offer
        get :true_jd_print
        get :permissions
        post :update_permissions
        get :assignment_selection
        post :update_assignments
        get :assignment_tenure_check_in_bypass
        patch :update_assignment_tenure_check_in_bypass
        get :required_assignment_gap_curiosity
        patch :resolve_required_assignment_gap_curiosity
        post :set_default_assignments
        get :kudos_points
        get 'ogos', to: 'company_teammates/ogos#about', as: :ogos
        get 'ogos/from', to: 'company_teammates/ogos#from', as: :ogos_from
        get 'ogos/feedback_requests', to: 'company_teammates/ogos#feedback_requests', as: :ogos_feedback_requests
        get 'ogos/source_from_slack', to: 'company_teammates/ogos#source_from_slack', as: :ogos_source_from_slack
        post 'ogos/slack_pogo_auto_refresh',
             to: 'company_teammates/slack_pogo_auto_refresh_subjects#create',
             as: :ogos_slack_pogo_auto_refresh
        delete 'ogos/slack_pogo_auto_refresh',
               to: 'company_teammates/slack_pogo_auto_refresh_subjects#destroy'
        get 'ogos/slack_search_runs',
            to: 'company_teammates/possible_observation_slack_search_runs#index',
            as: :ogos_slack_search_runs
        get 'ogos/slack_search_runs/:search_id',
            to: 'company_teammates/possible_observation_slack_search_runs#show',
            as: :ogos_slack_search_run
        post 'ogos/slack_search_runs/:search_id/re_consult',
             to: 'company_teammates/possible_observation_slack_search_runs#re_consult',
             as: :re_consult_ogos_slack_search_run
        get 'maap_teammate_growth', to: 'company_teammates/maap_teammate_growth#show', as: :maap_teammate_growth
        post 'maap_teammate_growth/run', to: 'company_teammates/maap_teammate_growth#run', as: :run_maap_teammate_growth
        get 'maap_teammate_growth/status', to: 'company_teammates/maap_teammate_growth#status', as: :maap_teammate_growth_status
        get 'my_growth/whole_person', action: :my_growth_whole_person, as: :my_growth_whole_person
        get 'my_growth/experiences', action: :my_growth_experiences, as: :my_growth_experiences
        get 'my_growth/abilities', action: :my_growth_abilities, as: :my_growth_abilities
        get 'my_growth/goals', action: :my_growth_goals, as: :my_growth_goals
        get 'my_growth/position_change', action: :my_growth_position_change, as: :my_growth_position_change
        get :position_assignment_ratings_research
        patch :update_next_goal_position
        get 'bulk_milestone_awards/new', to: 'company_teammates/bulk_milestone_awards#new', as: :new_bulk_milestone_award
        post 'bulk_milestone_awards/review', to: 'company_teammates/bulk_milestone_awards#review', as: :review_bulk_milestone_awards
        post 'bulk_milestone_awards', to: 'company_teammates/bulk_milestone_awards#create', as: :bulk_milestone_awards
        get 'ability_milestone_calibration',
            to: 'company_teammates/ability_milestone_calibrations#show',
            as: :ability_milestone_calibration
        patch 'ability_milestone_calibration',
              to: 'company_teammates/ability_milestone_calibrations#update'
        get 'ability_milestone_calibration/review',
            to: 'company_teammates/ability_milestone_calibrations#review',
            as: :review_ability_milestone_calibration
        post 'ability_milestone_calibration/reopen',
             to: 'company_teammates/ability_milestone_calibrations#reopen',
             as: :reopen_ability_milestone_calibration
        post 'ability_milestone_calibration/items/:item_id/award',
             to: 'company_teammates/ability_milestone_calibrations#award',
             as: :award_ability_milestone_calibration_item
      end

      resources :possible_observation_slack_searches,
                controller: 'company_teammates/possible_observation_slack_searches',
                only: [:create, :show, :destroy] do
        member do
          get :search_status
          get :download_raw_results
        end
        resources :batches,
                  controller: 'company_teammates/possible_observation_slack_search_batches',
                  only: [:show, :update] do
          member do
            get :extraction_status
            post :extract
            post :re_extract
            match :create_draft_observations, via: %i[post patch]
          end
        end
      end

      resources :slack_possible_observations,
                controller: 'company_teammates/slack_possible_observations',
                only: [] do
        member do
          post :dismiss
          post :promote
        end
      end
      
      resources :job_description_acknowledgements,
                controller: 'company_teammates/job_description_acknowledgements',
                only: [:index, :show, :create]

      # Notifications tab on the profile (digest preferences; editable by self, management chain, admins)
      resource :notifications, controller: 'company_teammates/notifications', only: [:show, :update] do
        post :send_gsd_test, on: :member
        post :send_interesting_things_test, on: :member
        post :send_about_me_test, on: :member
        post :send_one_on_one_test, on: :member
        post :send_weekly_digests_now, on: :member
      end

      # Unified check-ins page (spreadsheet-style giant form)
      resource :check_ins, controller: 'company_teammates/check_ins', only: [:show, :update] do
        post :save_and_redirect, on: :member
        get :review_most_recent, on: :member
        get :acknowledge, on: :member
        patch :update_acknowledgement, on: :member
        get :hub, on: :member
        get :up_next, on: :member
        post :refresh_engagement_health, on: :member
        post :waiting_nudge, on: :member
      end
      
      resource :one_on_one_link, controller: 'company_teammates/one_on_one_links', only: [:show, :create, :update] do
        member do
          get :overview
          post :recalculate_engagement_health
          get :detailed
          get :work_to_meet
          post 'sync', to: 'company_teammates/one_on_one_links#sync', as: :sync
          get 'sync_status', to: 'company_teammates/one_on_one_links#sync_status', as: :sync_status
          post 'associate_project', to: 'company_teammates/one_on_one_links#associate_project', as: :associate_project
          post 'disassociate_project', to: 'company_teammates/one_on_one_links#disassociate_project', as: :disassociate_project
          get 'asana/oauth/authorize', to: 'company_teammates/asana/oauth#authorize', as: :asana_oauth_authorize_one_on_one
        end
        resources :items, controller: 'company_teammates/one_on_one_links/items', only: [:show]
      end
      
      # Finalization flow (separate from check-ins)
      resource :finalization, controller: 'company_teammates/finalizations', only: [:show, :create] do
        patch :acknowledge, on: :member
      end
      
      # Employment tenures
      resources :employment_tenures, controller: 'company_teammates/employment_tenures', only: [:new, :create, :edit, :update, :destroy, :show] do
        collection do
          get :change
          get :add_history
        end
        member do
          get :employment_summary
        end
      end

      # Silent employment history corrections (manage_employment only)
      resource :employment_history_correction, only: [:show], controller: 'company_teammates/employment_history_corrections' do
        patch 'tenures/:tenure_id', action: :update_tenure, as: :tenure
        post :prepend
        post :connect_gap
      end
      
      # Asana OAuth (nested under company_teammates)
      get 'asana/oauth/authorize', to: 'company_teammates/asana/oauth#authorize', as: :asana_oauth_authorize
      delete 'asana/disconnect', to: 'company_teammates/asana/oauth#disconnect', as: :asana_disconnect

      # Slack search user OAuth (nested under company_teammates; distinct from org bot + linked Slack identity)
      get 'slack_search/oauth/authorize', to: 'company_teammates/slack_search/oauth#authorize', as: :slack_search_oauth_authorize
      delete 'slack_search/disconnect', to: 'company_teammates/slack_search/oauth#disconnect', as: :slack_search_disconnect

      # Jira Cloud OAuth (nested under company_teammates)
      get 'jira/oauth/authorize', to: 'company_teammates/jira/oauth#authorize', as: :jira_oauth_authorize
      delete 'jira/disconnect', to: 'company_teammates/jira/oauth#disconnect', as: :jira_disconnect

      # Google Meet transcript OAuth (nested under company_teammates; distinct from login Google)
      get 'google_meet/oauth/authorize', to: 'company_teammates/google_meet/oauth#authorize', as: :google_meet_oauth_authorize
      delete 'google_meet/disconnect', to: 'company_teammates/google_meet/oauth#disconnect', as: :google_meet_disconnect

      # Zoom transcript OAuth (nested under company_teammates)
      get 'zoom/oauth/authorize', to: 'company_teammates/zoom/oauth#authorize', as: :zoom_oauth_authorize
      delete 'zoom/disconnect', to: 'company_teammates/zoom/oauth#disconnect', as: :zoom_disconnect
    end
    
    # Teammates resource routes for position, assignments, and aspirations
    resources :teammates, module: :organizations, only: [] do
      get 'position_check_in', on: :member, to: 'teammates/position_check_ins#show', as: :position_check_in
      post 'position_check_in/start', on: :member, to: 'teammates/position_check_ins#start_check_in', as: :start_position_check_in
      resource :position, only: [:show, :update], controller: 'teammates/position' do
        post :create_employment, on: :member
        get :confirm_termination, on: :member
        post :process_termination, on: :member
        patch :clarity_check_in_grace_until, on: :member
      end
      resources :assignments, only: [:show], controller: 'teammates/assignments' do
        post :start_check_in, on: :member
        post :force_close_open_check_in, on: :member
      end
      resources :aspirations, only: [:show], controller: 'teammates/aspirations' do
        post :start_check_in, on: :member
        delete :destroy_open_check_in, on: :member
      end
      resources :abilities, only: [:show], controller: 'teammates/abilities' do
        resources :milestone_awards,
                  only: [:show],
                  controller: 'teammates/abilities/milestone_awards' do
          member do
            post :cosign
            post :decline
            post :request_cosign
            post :require_cosign
          end
        end
      end
      resource :slack_ogo_check_in_consult, only: [:show, :create],
               controller: 'teammates/slack_ogo_check_in_consults'
      resource :check_in_period_brief_consult, only: [:show, :create],
               controller: 'teammates/check_in_period_brief_consults'
    end
    
    # Positions management
    resources :positions, module: :organizations do
      collection do
        get :customize_view
        patch :update_view
        get :position_levels
      end
      member do
        get 'maap_clarity', to: 'positions/maap_clarity#show', as: :maap_clarity
        post 'maap_clarity/run', to: 'positions/maap_clarity#run', as: :run_maap_clarity
        get 'maap_clarity/status', to: 'positions/maap_clarity#status', as: :maap_clarity_status
        post :refresh_expectation_alignment_score
        get :archive
        patch :execute_archive
        patch :restore
        get :job_description
        get :manage_assignments
        patch :update_assignments
        get :manage_eligibility
        patch :update_eligibility
        get :quick_view
      end
      resource :ability_milestones, only: [:show, :update], module: :positions
      resource :maintainers, only: [:show, :update], module: :positions
      resource :cytoscape_graph_layout,
               only: %i[show update destroy],
               controller: "cytoscape_graph_layouts",
               defaults: { graph_kind: "position_reliance" }
      resources :maap_proposals, module: :positions do
        member do
          post :submit
          post :apply
          post :reject
        end
      end
    end
    
    # Titles management
    resources :titles, module: :organizations do
      member do
        post :clone_positions
        get :manage_paths
        patch :update_paths
        post :refresh_expectation_alignment_score
        get :archive
        patch :execute_archive
        patch :restore
        get :choose_clarity_document
        get :link_clarity_documents
        patch :link_clarity_documents
        get :quick_view
        get :seats_quick_view
      end
      resources :maap_proposals, module: :titles do
        member do
          post :submit
          post :apply
          post :reject
        end
      end
    end


    resources :position_major_levels, only: [:index, :show], module: :organizations
    resources :position_level_sets, only: [:show], param: :name, module: :organizations
    
    # OG Clarity Library (Documents / Blocks)
    # Static paths must be declared before clarity-library/:id or they match as ids.
    post "clarity-library/images",
         to: "organizations/clarity_library_images#create",
         as: :clarity_library_images
    get "clarity-library/embed-targets",
        to: "organizations/clarity_embed_targets#index",
        as: :clarity_embed_targets
    resources :clarity_albums, path: "clarity-library/albums", module: :organizations, except: [:destroy] do
      member do
        patch :archive
        get :manage_documents
        patch :manage_documents
      end
    end
    resources :clarity_documents, path: "clarity-library", module: :organizations, except: [:destroy] do
      collection do
        get :customize_view
        patch :update_view
      end
      member do
        delete :unlink_assignment
        get :manage_links
        patch :manage_links
        get :manage_albums
        patch :manage_albums
        get :blocks
        get :quick_view
        patch :archive
        patch :unarchive
        patch :reverify
        patch :autosave_draft
        get :review_draft
        post :publish
        delete :discard_draft
      end
      resources :drafts, only: [], controller: "clarity_document_drafts" do
        member do
          get :review
          post :publish
          delete :discard
        end
      end
      resources :draft_adopt_outcomes, only: [:show], controller: "clarity_document_draft_adopt_outcomes"
      resources :reactions, only: [:create], controller: "clarity_document_reactions"
    end
    get :clarity_library_health, to: "organizations/clarity_library_health#index"

    # Aspirations management
    resources :aspirations, module: :organizations do
      member do
        get :choose_manage_goals
        get :manage_goals
        get :associate_existing_goals
        post :associate_existing_goals
        post :refresh_expectation_alignment_score
        get :choose_clarity_document
        get :link_clarity_documents
        patch :link_clarity_documents
      end
      resources :goal_associations, module: :aspirations, only: [:create, :destroy]
    end
    
    # Goals management
    get "goals/bulk_edit", to: "organizations/goals_bulk_edit#show", as: :goals_bulk_edit
    post "goals/bulk_edit", to: "organizations/goals_bulk_edit#create", as: :goals_bulk_edit_create
    patch "goals/bulk_edit/:id", to: "organizations/goals_bulk_edit#update", as: :goals_bulk_edit_goal
    resources :goals, module: :organizations do
      collection do
        get :customize_view
        patch :update_view
        post :bulk_update_check_ins
        get :select_create
        get :bulk_new
        post :bulk_create
      end
      member do
        patch :start
        post :check_in
        post :advance_progressive_aim
        patch :set_timeframe
        patch :undelete
        get :weekly_update
        get :showcase
        get :quick_view
        get :choose_clarity_document
        get :link_clarity_documents
        patch :link_clarity_documents
      end
      resources :goal_links, only: [:create, :destroy] do
        collection do
          get :new_outgoing_link
          get :new_incoming_link
          get :choose_incoming_link
          get :associate_existing_incoming
          post :associate_existing_incoming
          get :choose_outgoing_link
          get :associate_existing_outgoing
          post :associate_existing_outgoing
        end
      end
      resources :goal_linked_works, only: [:new, :create, :destroy] do
        member do
          post :refresh
        end
        collection do
          post :refresh_all
          get :asana
          get :slack
          get :jira
          post :interest
        end
      end
    end
    
    # GIF search
    get 'gifs/search', to: 'organizations/gifs#search'
    
    # External people (non-teammates who have given OGOs in this org, e.g. public FR)
    resources :external_people, only: [:show], module: :organizations

    # Observations management
    resources :observations, module: :organizations do
      collection do
        get :select_type  # Type selection page
        get :new_kudos  # Kudos-specific observation creation
        get :new_feedback  # Feedback-specific observation creation
        get :new_quick_note  # Quick note-specific observation creation
        get :journal  # Shortcut to apply "My Journal" workspace
        get :quick_new  # Quick observation creation from check-ins
        get :filtered_observations  # Filtered observations page (overlay) for check-ins
        get :customize_view
        patch :update_view
        post :skip_all_gsd_notifications
      end
      member do
        patch :convert_to_generic
        patch :convert_to_kudos
        patch :restore  # Restore soft-deleted observation
        get :set_ratings, action: :set_ratings
        post :set_ratings, action: :set_ratings
        get :review, action: :review
        post :create_observation, action: :create_observation
        get :share_publicly
        get :share_privately
        post :post_to_slack, action: :post_to_slack
        post :skip_gsd_notification
        post :award_kudos, action: :award_kudos
        post :award_celebratory_kudos, action: :award_celebratory_kudos
        get :add_assignments  # Add assignments to draft observation
        get :add_aspirations  # Add aspirations to draft observation
        get :add_abilities    # Add abilities to draft observation
        get :manage_observees    # Manage observees for draft observation
        patch :save_and_add_assignments  # Save draft and navigate to add assignments
        post :add_rateables  # Add rateables to draft observation
        patch :manage_observees   # Manage observees for draft observation
        # Support both PATCH and POST (forms submit POST with _method='patch')
        patch :update_draft, constraints: { id: /(\d+|new)/ }  # Update draft observation (supports 'new' for new records)
        post :update_draft, constraints: { id: /(\d+|new)/ }, to: 'observations#update_draft'  # POST with _method override
        post :cancel, constraints: { id: /(\d+|new)/ }  # Cancel and optionally save draft if story has content (supports 'new' for new records)
        post :publish, constraints: { id: /(\d+|new)/ }  # Publish draft observation (supports 'new' for new records)
        post :confirm_transcript_ogo
        post :ogo_quality_consult, to: 'observations/ogo_quality_consults#create',
                                   as: :ogo_quality_consult,
                                   constraints: { id: /(\d+|new)/ }
        get :ogo_quality_consult_status, to: 'observations/ogo_quality_consults#status',
                                         as: :ogo_quality_consult_status,
                                         constraints: { id: /(\d+|new)/ }
      end
    end
    
    # Feedback Requests management
    resources :feedback_requests, module: :organizations do
      collection do
        get :as_subject
        get :requested_for_others
      end
      member do
        get :select_focus
        patch :update_focus
        get :feedback_prompt
        patch :update_questions
        get :select_respondents
        patch :update_respondents
        post :add_respondent
        delete :remove_respondent
        get :answer
        post :submit_answers
        post :skip
        post :notify_respondents
        post :archive
        post :restore
        post :question_clarity_consult,
             to: 'feedback_requests/question_clarity_consults#create',
             as: :question_clarity_consult
        get :question_clarity_consult_status,
            to: 'feedback_requests/question_clarity_consults#status',
            as: :question_clarity_consult_status
      end
    end
    
    # Kudos Rewards management
    namespace :kudos_rewards, module: 'organizations/kudos_rewards' do
      get 'leaderboard', to: 'leaderboard#show', as: :leaderboard
      resource :economy, only: [:show, :edit, :update], controller: 'economy'
      resources :transactions, only: [:index]
      resources :bank_awards, only: [:index, :new, :create]
      resources :rewards, only: [:index, :show, :new, :create, :edit, :update, :destroy] do
        member do
          post :restore
        end
      end
      resources :redemptions, only: [:index, :show, :new, :create] do
        member do
          post :fulfill
          post :cancel
        end
      end
    end

    # Insights analytics
    namespace :insights, module: :organizations do
      get '/', to: 'insights#index'
      get 'og_scorecard', to: 'insights#og_scorecard'
      patch 'og_scorecard/thresholds', to: 'insights#update_og_scorecard_thresholds', as: :og_scorecard_thresholds
      get 'real_og_leaders', to: 'insights#real_og_leaders'
      get 'observations/values_counts/download', to: 'insights#observations_values_counts_download', as: :observations_values_counts_download
      get 'observations', to: 'insights#observations'
      get 'feedback_requests', to: 'insights#feedback_requests'
      get 'og_consultations', to: 'insights#og_consultations'
      get 'prompts/download', to: 'insights#prompts_download'
      get 'prompts', to: 'insights#prompts'
      get 'seats', to: 'insights#seats'
      get 'seats_titles_positions', to: 'insights#seats_titles_positions'
      get 'assignments', to: 'insights#assignments'
      get 'clarity_library', to: 'insights#clarity_library'
      get 'abilities', to: 'insights#abilities'
      get 'milestones', to: 'insights#milestones'
      get 'values', to: 'insights#values'
      get 'goals', to: 'insights#goals'
      get 'teams', to: 'insights#teams'
      get 'departments', to: 'insights#departments'
      get 'who_is_doing_what', to: 'insights#who_is_doing_what'
      post 'who_is_doing_what/bulk_enable_digest', to: 'insights#bulk_enable_digest', as: :who_is_doing_what_bulk_enable_digest
      get 'check_ins_progress', to: 'insights#check_ins_progress'
      get 'acknowledgements', to: 'insights#acknowledgements'
    end
    
    # Seats management
    resources :seats, module: :organizations, except: [:destroy] do
      collection do
        post :create_missing_employee_seats
        post :create_missing_title_seats
        get :customize_view
        patch :update_view
      end
      member do
        patch :reconcile
        get :manage_titles
        patch :update_titles
        get :archive
        patch :execute_archive
        patch :restore
        get :choose_clarity_document
        get :link_clarity_documents
        patch :link_clarity_documents
        get :quick_view
      end
      resources :maap_proposals, module: :seats do
        member do
          post :submit
          post :apply
          post :reject
          get :markdown
        end
        collection do
          post :upload_markdown
          get :markdown_template
        end
      end
    end
    
    # Departments management
    resources :departments, module: :organizations, except: [:destroy] do
      collection do
        get :customize_view
        patch :update_view
      end
      resource :position_eligibility_defaults, only: [:show],
               controller: 'departments/position_eligibility_defaults' do
        get 'minors/:minor/edit', action: :edit_minor, as: :edit_minor
        patch 'minors/:minor', action: :update_minor, as: :update_minor
      end
      member do
        get :quick_view
        patch :archive
        get :associate_abilities
        patch :update_abilities_association
        get :associate_aspirations
        patch :update_aspirations_association
        get :associate_titles
        patch :update_titles_association
        get :associate_assignments
        patch :update_assignments_association
        get :choose_clarity_document
        get :link_clarity_documents
        patch :link_clarity_documents
      end
    end

    # Teams management (new standalone model)
    resources :teams, module: :organizations do
      collection do
        get :customize_view
        patch :update_view
      end
      member do
        get :quick_view
        patch :archive
        get :manage_members
        patch :update_members
        get :manage_assignment_needs
        patch :update_assignment_needs
        get :manage_primary_outcomes
        patch :update_primary_outcomes
        get :manage_maintained_objects
        patch :update_maintained_objects
        get :choose_clarity_document
        get :link_clarity_documents
        patch :link_clarity_documents
      end
      resources :assignment_needs, only: [], module: :teams do
        member do
          get :manage_coverers
          patch :update_coverers
        end
      end
      resource :team_asana_link, path: 'asana_link', only: [:show, :create, :update], controller: 'teams/team_asana_links' do
        member do
          post :sync
          post :associate_project
          post :disassociate_project
        end
        resources :items, only: [:show], controller: 'teams/team_asana_links/items'
      end
    end
    
    # Search functionality
    resource :search, only: [:show], module: :organizations, controller: 'search' do
      get :suggestions
      get :results
      get :recents
      delete :recent_search
      delete :recent_searches
    end
    resources :ask_ogs, only: [:create, :show], module: :organizations, controller: 'ask_og' do
      get :panel, on: :collection
      member do
        get :status
        post :confirm
        post :reply
        post :continue_offer
      end
    end
    resources :mcp_access_tokens, only: [:index, :create, :destroy], module: :organizations
    get 'sitemap', to: 'organizations/sitemap#show', as: :sitemap
    
    # Slack integration nested under organizations
    resource :slack, only: [:show], module: :organizations, controller: 'slack' do
      collection do
        get :test_connection
        get :list_channels
        post :post_test_message
        get :configuration_status
        patch :update_configuration
        
        # OAuth routes
        get 'oauth/authorize', to: 'slack/oauth#authorize'
        get 'oauth/callback', to: 'slack/oauth#callback'
        delete 'oauth/uninstall', to: 'slack/oauth#uninstall'
        
        # Debug endpoints
        get :debug_channels
        get :list_all_channel_types
        get :debug_responses
        get :test_pagination
        
        # Bulk management pages
        get :teammates, to: 'slack/teammates#index'
        patch :update_teammate_association, to: 'slack/teammates#update'
        
        get :channels, to: 'slack/channels#index'
        post :refresh_channels, to: 'slack/channels#refresh_channels'
        post :refresh_groups, to: 'slack/channels#refresh_groups'

        # Per-organization channel settings (overlay UX)
        get 'channels/:target_organization_id/edit',
            to: 'slack/channels#edit',
            as: :edit_channel
        patch 'channels/:target_organization_id',
              to: 'slack/channels#update',
              as: :channel
        # Company-only channel settings (huddle review)
        get 'channels/:target_organization_id/edit-company',
            to: 'slack/channels#edit_company',
            as: :edit_company_channel
        patch 'channels/:target_organization_id/update-company',
              to: 'slack/channels#update_company',
              as: :company_channel
        # Per-team huddle channel settings
        get 'channels/teams/:team_id/edit',
            to: 'slack/channels#edit_team',
            as: :edit_team_channel
        patch 'channels/teams/:team_id',
              to: 'slack/channels#update_team',
              as: :team_channel
      end
    end
  end
  
  # Huddles routes
  resources :huddles, only: [:index, :show, :new, :create] do
    member do
      get :feedback
      post :submit_feedback
      get :join
      post :join_huddle
      get :direct_feedback

      
      post :post_start_announcement_to_slack
      get :notifications_debug
    end
    
    collection do
      post :start_huddle_from_team
      post :post_weekly_summary
    end
  end
  
  # Past huddles for participants
  get '/my-huddles', to: 'huddles#my_huddles', as: :my_huddles
  
  # People routes - only public view and employment tenures remain
  resources :people, only: [] do
    member do
      get :public
    end
    resources :assignments, only: [:show], module: :people
    resources :milestone_certificates, only: [:show], module: :people, path: 'milestones' do
      member do
        post :track_event
      end
    end
  end

  # Organization access permissions - moved to organization namespace

  # Impersonation routes
  resources :impersonations, only: [:create, :destroy]

  # OG-admin LLM cost visibility
  get 'admin/llm_invocations', to: 'llm_invocations#show', as: :admin_llm_invocations

  # OG-admin PgSearch rebuild
  post 'admin/pg_search_rebuild', to: 'pg_search_rebuilds#create', as: :admin_pg_search_rebuild

  # Interest submissions for coming soon features
  resources :interest_submissions, path: 'interest', only: [:index, :new, :create, :show]

  # Change logs
  resources :change_logs, only: [:index, :show, :new, :create, :edit, :update, :destroy]

  # Identity management
  post '/profile/identities/connect_google', to: 'people#connect_google_identity', as: :connect_google_identity
  delete '/profile/identities/:id', to: 'people#disconnect_identity', as: :disconnect_identity

  # User preferences
  resource :user_preferences, only: [] do
    patch :vertical_nav, on: :collection, to: 'user_preferences#update_vertical_nav'
    patch :vertical_nav_mode, on: :collection, to: 'user_preferences#update_vertical_nav_mode'
    patch :nav_layout, on: :collection, to: 'user_preferences#update_nav_layout'
  end
  
  # Test-only routes (only loaded in test environment)
  if Rails.env.test?
    namespace :test do
      get 'auth/sign_in', to: 'auth#sign_in'
      post 'auth/sign_in', to: 'auth#sign_in'
      get 'auth/sign_out', to: 'auth#sign_out'
      post 'auth/sign_out', to: 'auth#sign_out'
      get 'auth/current_user', to: 'auth#current_user'
    end
  end
  
  # Session management
  delete '/logout', to: 'application#logout', as: :logout
  
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Coming Soon placeholder pages
  get '/seats', to: 'pages#seats_coming_soon', as: :seats_coming_soon
  get '/aspirations', to: 'pages#aspirations_coming_soon', as: :aspirations_coming_soon
  get '/observations', to: 'pages#observations_coming_soon', as: :observations_coming_soon
  get '/good-issues', to: 'pages#good_issues_coming_soon', as: :good_issues_coming_soon
  get '/diverge-converge', to: 'pages#diverge_converge_coming_soon', as: :diverge_converge_coming_soon
  get '/team-signals', to: 'pages#team_signals_coming_soon', as: :team_signals_coming_soon
  get '/okr3-management', to: 'pages#okr3_management_coming_soon', as: :okr3_management_coming_soon
  get '/hypothesis-management', to: 'pages#hypothesis_management_coming_soon', as: :hypothesis_management_coming_soon
  get '/eligibility-reviews', to: 'pages#eligibility_reviews_coming_soon', as: :eligibility_reviews_coming_soon
  
  # Public marketing / founder pages
  get '/solutions', to: 'pages#solutions', as: :solutions
  get '/flow-state', to: 'pages#flow_state', as: :flow_state
  get '/og3-goals', to: 'pages#og3_goals', as: :og3_goals
  get '/eos', to: 'pages#eos', as: :eos
  get '/in-the-gruuv', to: 'pages#in_the_gruuv', as: :in_the_gruuv
  get '/pricing', to: 'pages#pricing', as: :pricing
  get '/start-free', to: 'pages#start_free', as: :start_free
  get '/about', to: 'pages#about', as: :about
  get '/new-us', to: 'pages#new_us', as: :new_us
  get '/ar3', to: redirect('/new-us')

  # Overview pages for Level 2 navigation
  get '/position-management', to: 'pages#position_management_overview', as: :position_management_overview
  get '/milestones', to: 'pages#milestones_overview', as: :milestones_overview
  get '/huddles-overview', to: 'pages#huddles_overview', as: :huddles_overview
  get '/accountability', to: 'pages#accountability', as: :accountability
  
  # Close tab page (for operations that open new tabs)
  get '/close_tab', to: 'pages#close_tab', as: :close_tab

  # Public MAAP routes
  get '/public_maap', to: 'public_maap/index#index', as: :public_maap
  
  # Public MAAP under organizations namespace
  resources :organizations, only: [] do
    get 'public_maap', to: 'organizations/public_maap#show', as: :public_maap
    
    namespace :public_maap, module: 'organizations/public_maap' do
      resources :positions, only: [:index, :show], controller: 'positions'
      resources :assignments, only: [:index, :show], controller: 'assignments'
      resources :abilities, only: [:index, :show], controller: 'abilities'
      resources :aspirations, only: [:index, :show], controller: 'aspirations'
      resources :departments, only: [:show], controller: 'departments'
    end
    
    # Kudos (public observation links)
    get 'kudos', to: 'organizations/kudos#index', as: :kudos
    get 'kudos/:date/:id', to: 'organizations/kudos#show', as: :kudo
  end

  # ENM Alignment Typology App (completely isolated namespace)
  namespace :enm do
    root 'home#index'
    
    resources :assessments, only: [:new, :create, :show, :edit, :update], param: :code do
      member do
        get 'phase/:phase', to: 'assessments#show_phase', as: :phase
        patch 'phase/:phase', to: 'assessments#update_phase'
      end
    end
    
    resources :partnerships, only: [:new, :create, :show, :edit, :update], param: :code do
      member do
        post :add_assessment
        delete 'remove_assessment/:assessment_code', to: 'partnerships#remove_assessment', as: :remove_assessment
      end
    end
  end

  # Missing resources index pages (public, no authentication)
  get '/missing_resources', to: 'missing_resources#index', as: :missing_resources
  get '/missing_resource_requests', to: 'missing_resources#requests_index', as: :missing_resource_requests

  # Catch-all route for unmatched paths (must be last)
  # This handles all 404s and sends them to the missing resources controller
  get '*path', to: 'missing_resources#show', as: :missing_resource, constraints: lambda { |req| !req.path.start_with?('/rails/active_storage') }

  # Defines the root path route ("/")
  # root "posts#index"
end
