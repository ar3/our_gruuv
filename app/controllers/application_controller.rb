require 'ostruct'

class ApplicationController < ActionController::Base
  include Pundit::Authorization
  include Pagy::Backend
  
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern
  
  layout :determine_layout
  
  # Allow CSRF token validation for ngrok domains
  protect_from_forgery with: :exception, prepend: true
  
  # Global exception handler to prevent silent failures
  rescue_from StandardError, with: :handle_unexpected_error
  
  def logout
    session.clear
    redirect_to root_path, notice: 'You have been logged out successfully!'
  end
  
  helper_method :current_company_teammate
  helper_method :current_person
  helper_method :current_organization
  helper_method :impersonating?
  helper_method :authenticated?
  helper_method :person_only_session?
  helper_method :impersonating_teammate
  helper_method :recent_page_visits, :sidebar_recent_page_visits
  helper_method :current_user_preferences
  helper_method :determine_layout
  helper_method :embed_mode?
  
  private

  # Compact iframe embeds for Clarity Library (?embed=1): strip app chrome.
  def embed_mode?
    params[:embed].to_s == "1"
  end

  
  def handle_unexpected_error(exception)
    # Always capture exception in Sentry - never swallow it
    capture_error_in_sentry(exception, {
      method: 'handle_unexpected_error',
      controller: controller_name,
      action: action_name
    })
    
    Rails.logger.error "ApplicationController: Unexpected error in #{controller_name}##{action_name}: #{exception.class.name}: #{exception.message}"
    Rails.logger.error exception.backtrace.join("\n")
    
    # Don't handle errors in development/test - let them bubble up for debugging
    if Rails.env.development? || Rails.env.test?
      raise exception
    end
    
    # In production, show a generic error page
    respond_to do |format|
      format.html { render 'shared/error', status: :internal_server_error }
      format.json { render json: { error: 'An unexpected error occurred' }, status: :internal_server_error }
    end
  end
  
  
  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized
  rescue_from ActionController::RoutingError, with: :handle_routing_error
  
  # Set up PaperTrail controller info for request tracking
  before_action :set_paper_trail_controller_info
  
  # Track page visits for recently visited feature
  after_action :track_page_visit
  after_action :close_unlocked_vertical_nav_on_redirect
  
  # Override Pundit's default user method to use current_company_teammate
  def pundit_user
    @pundit_user ||= OpenStruct.new(
      user: current_company_teammate,
      impersonating_teammate: impersonating_teammate
    )
  end
  
  # Helper method to capture errors in Sentry with context
  def capture_error_in_sentry(error, context = {})
    Sentry.capture_exception(error) do |event|
      # Add controller context if available
      if respond_to?(:controller_name) && respond_to?(:action_name)
        event.set_context('controller', {
          controller: controller_name,
          action: action_name
        })
        
        # Add params if available and filtered
        if respond_to?(:params) && params.respond_to?(:except)
          filtered_params = params.except(:controller, :action, :password, :password_confirmation)
          # Convert ActionController::Parameters to Hash for Sentry
          params_hash = filtered_params.respond_to?(:to_unsafe_h) ? filtered_params.to_unsafe_h : filtered_params
          event.set_context('params', params_hash)
        end
      end
      
      # Add custom context
      context.each do |key, value|
        # Sentry expects context values to be hashes or simple values
        if value.is_a?(Hash)
          event.set_context(key.to_s, value)
        else
          event.set_context(key.to_s, { value: value.to_s })
        end
      end
      
      # Add user context if available (safe navigation in case person is nil)
      if respond_to?(:current_company_teammate) && current_company_teammate
        person = current_company_teammate.person
        if person
          event.set_user(
            id: person.id,
            email: person.email,
            name: person.display_name
          )
        end
      end
    end
  end
  
  def handle_standard_error(exception)
    # Capture the error in Sentry
    capture_error_in_sentry(exception, {
      method: 'global_error_handler',
      controller: controller_name,
      action: action_name
    })
    
    # Log the error
    Rails.logger.error "🚨 GLOBAL_ERROR_HANDLER: #{exception.class} - #{exception.message}"
    Rails.logger.error "🚨 GLOBAL_ERROR_HANDLER: Backtrace: #{exception.backtrace.first(10).join("\n")}"
    
    # In development, re-raise the exception to see the full error page
    if Rails.env.development?
      raise exception
    else
      # In production, show a generic error page
      flash[:error] = "An unexpected error occurred. Please try again."
      redirect_back(fallback_location: root_path)
    end
  end
  
  private
  
  def authenticate_person!
    unless current_company_teammate
      redirect_unauthenticated_to_login!
    end
  end

  # Allows a Person session without a CompanyTeammate (phone-only /me).
  # Do not use this on org-namespaced controllers.
  def authenticate_person_only!
    unless current_person
      redirect_unauthenticated_to_login!
    end
  end

  # After phone OTP (or similar): set person session; attach a teammate session only if one exists.
  # Does not create OurGruuv Demo teammates.
  def establish_person_session!(person)
    raise ArgumentError, 'person required' if person.blank?

    session[:current_person_id] = person.id
    teammate = person.active_teammates.first
    if teammate
      session[:current_company_teammate_id] = teammate.id
    else
      session.delete(:current_company_teammate_id)
    end
    remove_instance_variable(:@current_company_teammate) if defined?(@current_company_teammate)
    remove_instance_variable(:@current_person) if defined?(@current_person)
    remove_instance_variable(:@current_organization) if defined?(@current_organization)
  end

  # Store the intended destination, then send unauthenticated visitors to /login.
  # After OAuth, AuthController consumes session[:return_to].
  def redirect_unauthenticated_to_login!(message: "You must be logged in to access this page", flash_key: :error)
    store_location_for_login
    flash[flash_key] = message
    redirect_to login_path
  end

  def store_location_for_login
    return if request.path == login_path
    return if request.path.start_with?("/auth/")

    candidate = if request.get? || request.head?
      request.fullpath
    else
      # Do not replay non-GET; send them to the resource's GET URL.
      request.path
    end

    safe = safe_return_to_path(candidate)
    session[:return_to] = safe if safe
  end

  def consume_return_to_path
    path = safe_return_to_path(session.delete(:return_to))
    path
  end

  # Only same-app relative paths (block open redirects).
  def safe_return_to_path(path)
    return nil if path.blank?

    path = path.to_s
    return nil unless path.start_with?("/")
    return nil if path.start_with?("//")
    return nil if path.include?("://")
    return nil if path == login_path
    return nil if path.start_with?("/auth/")

    path
  end
  
  def user_not_authorized
    # For huddle-related actions where user is not a participant, redirect to join page
    if @_pundit_policy_record.is_a?(Huddle) && 
       [:feedback?, :submit_feedback?, :summary?].include?(@_pundit_policy_query&.to_sym)
      flash[:alert] = "Please join the huddle before accessing this page."
      redirect_to join_huddle_path(@_pundit_policy_record)
      return
    end
    
    # For person-related actions, redirect to public view if possible
    if @_pundit_policy_record.is_a?(Person) && 
       [:show?, :teammate?, :manager?, :view_check_ins?].include?(@_pundit_policy_query&.to_sym)
      flash[:alert] = "You don't have permission to view that profile. Here's the public information that's available to you."
      redirect_to public_person_path(@_pundit_policy_record)
      return
    end
    
    # Default: redirect to homepage to prevent redirect loops
    flash[:alert] = "You don't have permission to access that resource. Please contact your administrator if you believe this is an error."
    redirect_to root_path
  end

  def handle_routing_error(exception)
    # Don't send RoutingError to Sentry - we handle it ourselves
    # Redirect to missing resources page with the path
    path = request.path
    redirect_to missing_resource_path(path: path), status: :not_found
  end
  


  # Override Pundit's authorize method to capture context for custom redirects
  def authorize(record, query = nil, **options)
    query ||= params[:action].to_s + "?"
    
    @_pundit_policy_record = record
    @_pundit_policy_query = query
    
    super(record, query, **options)
  end
  
  def determine_layout
    return "embed" if embed_mode?
    return "application" unless current_company_teammate

    if current_user_preferences&.alternative_nav_layout?
      "authenticated-content-first-navigation"
    else
      "authenticated-vertical-navigation"
    end
  end

  
  def current_company_teammate
    return @current_company_teammate if defined?(@current_company_teammate)

    # In test environment, allow RSpec mocks to override
    if Rails.env.test? && respond_to?(:current_company_teammate_mock)
      return current_company_teammate_mock if current_company_teammate_mock
    end
    
    if session[:current_company_teammate_id]
      begin
        # Load teammate with organization
        # Note: company_label_preferences association only exists on Company, not Department/Team
        # We load it conditionally to avoid association errors for non-Company organizations
        @current_company_teammate = CompanyTeammate.includes(:organization).find(session[:current_company_teammate_id])
        # Eager load company_label_preferences only if organization is a Company
        if @current_company_teammate.organization.company?
          # Use preload to avoid N+1 queries, but only for Company organizations
          ActiveRecord::Associations::Preloader.new(
            records: [@current_company_teammate.organization],
            associations: :company_label_preferences
          ).call
        end
        # Ensure teammate is still active (not terminated)
        if @current_company_teammate.last_terminated_at.present?
          # Teammate was terminated, clear session
          session.delete(:current_company_teammate_id)
          @current_company_teammate = nil
          flash[:error] = "Your session has expired. Please log in again."
        end
      rescue ActiveRecord::RecordNotFound
        # Clear the invalid session
        session.delete(:current_company_teammate_id)
        @current_company_teammate = nil
        
        # Show error message
        flash[:error] = "Your session has expired or is invalid. Please log in again."
      end
    else
      @current_company_teammate = nil
    end
    @current_company_teammate
  end

  # Person from teammate session, or person-only session (phone login without a teammate).
  def current_person
    return @current_person if defined?(@current_person)

    @current_person = current_company_teammate&.person
    if @current_person.nil? && session[:current_person_id].present?
      @current_person = Person.find_by(id: session[:current_person_id])
      session.delete(:current_person_id) if @current_person.nil?
    end
    @current_person
  end

  # Helper method that delegates to current_company_teammate.organization
  def current_organization
    return @current_organization if defined?(@current_organization)

    @current_organization = current_company_teammate&.organization
  end
  
  # Helper method to get or create user preferences
  def current_user_preferences
    return nil unless current_person
    @current_user_preferences ||= UserPreference.for_person(current_person)
  end

  # Try to detect timezone from request headers
  def detect_timezone_from_request
    # Try to get timezone from Accept-Language header (limited but available)
    accept_language = request.headers['Accept-Language']
    if accept_language
      # Extract locale and try to map to timezone
      locale = accept_language.split(',').first&.strip
      timezone = map_locale_to_timezone(locale)
      return timezone if timezone && ActiveSupport::TimeZone.all.map(&:name).include?(timezone)
    end
    
    # Fallback to Eastern Time
    'Eastern Time (US & Canada)'
  end

  # Map common locales to timezones
  def map_locale_to_timezone(locale)
    return nil unless locale
    
    # Common locale to timezone mappings
    mappings = {
      'en-US' => 'Eastern Time (US & Canada)',
      'en-CA' => 'Eastern Time (US & Canada)',
      'en-GB' => 'London',
      'en-AU' => 'Sydney',
      'en-NZ' => 'Wellington',
      'fr-CA' => 'Eastern Time (US & Canada)',
      'fr-FR' => 'Paris',
      'de-DE' => 'Berlin',
      'es-ES' => 'Madrid',
      'es-MX' => 'Central Time (US & Canada)',
      'pt-BR' => 'Brasilia',
      'ja-JP' => 'Tokyo',
      'ko-KR' => 'Seoul',
      'zh-CN' => 'Beijing',
      'zh-TW' => 'Taipei'
    }
    
    mappings[locale] || mappings[locale.split('-').first]
  end

  # Impersonation helper methods
  def impersonating?
    session[:impersonating_teammate_id].present?
  end

  def authenticated?
    current_company_teammate.present?
  end

  def person_only_session?
    current_person.present? && current_company_teammate.nil?
  end

  def impersonating_teammate
    begin
      return @impersonating_teammate = nil unless session[:impersonating_teammate_id].present?
      @impersonating_teammate ||= CompanyTeammate.find(session[:impersonating_teammate_id])
    rescue ActiveRecord::RecordNotFound
      nil
    end
  end

  def start_impersonation(teammate)
    clear_request_identity_cache

    # Use Pundit policy for authorization (check if real user can impersonate the teammate's person)
    return false unless policy(teammate.person).can_impersonate?
    session[:impersonating_teammate_id] = session[:current_company_teammate_id]
    session[:current_company_teammate_id] = teammate.id
    raise "Impersonation failed because current_company_teammate.id (#{current_company_teammate&.id}) != teammate.id (#{teammate.id})" if current_company_teammate&.id != teammate.id
    true
  end

  def stop_impersonation
    return false unless impersonating?
    clear_request_identity_cache

    session[:current_company_teammate_id] = session[:impersonating_teammate_id]
    session.delete(:impersonating_teammate_id)
    true
  end
  
  # Set PaperTrail controller info for request tracking
  def set_paper_trail_controller_info
    # Only set controller info that can be stored in the meta JSONB column
    PaperTrail.request.controller_info = {
      current_teammate_id: current_company_teammate&.id,
      impersonating_teammate_id: impersonating? ? session[:impersonating_teammate_id] : nil
    }
    # Attribute versions to the signed-in company teammate when present (teammates.id / teammates table)
    PaperTrail.request.whodunnit = current_company_teammate.id.to_s if current_company_teammate
  end

  # Ensure person has at least one active teammate, creating "OurGruuv Demo" teammate if needed
  def ensure_teammate_for_person(person)
    return nil unless person
    
    # Find active teammates (not terminated)
    active_teammates = person.active_teammates
    
    # If person has active teammates, return the first one
    return active_teammates.first if active_teammates.any?
    
    # No active teammates - create one in "OurGruuv Demo" organization
    demo_org = Organization.find_by(name: 'OurGruuv Demo')
    unless demo_org
      Rails.logger.error "OurGruuv Demo organization not found! Run db:seed to create it."
      raise "OurGruuv Demo organization not found. Please run db:seed."
    end
    
    # Create CompanyTeammate as a follower (no employment dates)
    person.company_teammates.create!(
      organization: demo_org,
      first_employed_at: nil,
      last_terminated_at: nil
    )
  end

  # Ensure teammate is a CompanyTeammate for the root company
  def ensure_company_teammate(teammate)
    return nil unless teammate

    return teammate if teammate.is_a?(CompanyTeammate)

    active_teammates = teammate.person.active_teammates
    return active_teammates.first if active_teammates.any?

    root_company = teammate.organization.root_company || teammate.organization

    teammate.person.company_teammates.find_or_create_by!(
      organization: root_company
    ) do |t|
      t.first_employed_at = nil
      t.last_terminated_at = nil
    end
  end

  def sidebar_recent_page_visits
    SearchRecents.sidebar_pages(person: current_person)
  end

  # Helper method for recent page visits
  # Returns combined list: top 3 most visited + top 3 most recent (deduped)
  def recent_page_visits
    return [] unless current_person
    
    # Get top 3 most visited pages
    most_visited = PageVisit.for_person(current_person).lifetime.most_visited.limit(3).to_a
    
    # Get top 3 most recent pages
    most_recent = PageVisit.for_person(current_person).lifetime.recent.limit(3).to_a
    
    # Get IDs of most visited pages to dedupe
    most_visited_ids = most_visited.map(&:id).to_set
    
    # Filter out duplicates from most_recent (if a page is in most_visited, exclude from recent)
    recent_deduped = most_recent.reject { |visit| most_visited_ids.include?(visit.id) }
    
    # Combine: most visited first, then recent (deduped)
    most_visited + recent_deduped
  end

  # Track page visits for recently visited feature.
  # Skips: no person, impersonation, non-HTML, XHR, Turbo Frames, `/`, `/api`.
  def track_page_visit
    return unless current_person
    return if impersonating?
    return if request.path == '/' || request.path == root_path
    return unless request.format.html?
    return if request.xhr?
    return if turbo_frame_request?
    return if request.path.start_with?('/api')
    
    # Get page title from rendered HTML response
    # Extract from <title> tag in the response body
    page_title = begin
      if response.body.present?
        # Extract title from HTML response
        title_match = response.body.match(/<title[^>]*>([^<]+)<\/title>/i)
        if title_match && title_match[1].present?
          title_match[1].strip
        else
          "#{controller_name.humanize} #{action_name.humanize}"
        end
      else
        "#{controller_name.humanize} #{action_name.humanize}"
      end
    rescue => e
      # Fallback to controller/action name
      Rails.logger.warn "PageVisit: Could not extract title: #{e.message}"
      "#{controller_name.humanize} #{action_name.humanize}"
    end
    
    # Get full URL with query params
    url = request.fullpath
    
    # Get user agent
    user_agent = request.user_agent
    PageVisitJob.perform_later(current_person.id, url, page_title, user_agent)
  rescue => e
    # Don't let tracking errors break the request
    Rails.logger.error "PageVisit tracking error: #{e.class} - #{e.message}"
    Rails.logger.error e.backtrace.first(5).join("\n")
  end

  def clear_request_identity_cache
    remove_instance_variable(:@current_company_teammate) if defined?(@current_company_teammate)
    remove_instance_variable(:@current_person) if defined?(@current_person)
    remove_instance_variable(:@current_organization) if defined?(@current_organization)
    remove_instance_variable(:@pundit_user) if defined?(@pundit_user)
    remove_instance_variable(:@current_user_preferences) if defined?(@current_user_preferences)
    @impersonating_teammate = nil
  end

  # Close vertical nav after redirects unless it is locked open.
  def close_unlocked_vertical_nav_on_redirect
    return unless response.redirect?
    return unless current_user_preferences
    return if current_user_preferences.vertical_nav_locked?
    return unless current_user_preferences.vertical_nav_open?

    current_user_preferences.update_preference(:vertical_nav_open, false)
  end
end
