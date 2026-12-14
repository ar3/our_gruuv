class UserPreferencesController < ApplicationController
  before_action :authenticate_user!

  VERTICAL_NAV_MODES = %w[locked_open closed_unless_opened].freeze
  NAV_LAYOUTS = UserPreference::NAV_LAYOUTS

  def update_vertical_nav
    authorize current_user_preferences, :update_vertical_nav?

    locked_changed = false

    if params[:open].present?
      current_user_preferences.update_preference(:vertical_nav_open, params[:open] == 'true')
    end

    if params[:locked].present?
      previous_locked = current_user_preferences.vertical_nav_locked?
      locked = params[:locked] == 'true' || params[:locked] == true
      current_user_preferences.update_preference(:vertical_nav_locked, locked)
      locked_changed = (previous_locked != locked)

      # When locking, ensure nav is open
      if locked
        current_user_preferences.update_preference(:vertical_nav_open, true)
      end
    end

    # Keep mode as an explicit user choice unless lock state changes.
    # Opening/closing the nav should be temporary UI state, not a mode change.
    if locked_changed
      sync_vertical_nav_mode_from_open_and_locked!
    end
    
    respond_to do |format|
      format.html { redirect_back(fallback_location: root_path, notice: 'Navigation preference updated') }
      format.json {
        render json: {
          open: current_user_preferences.vertical_nav_open?,
          locked: current_user_preferences.vertical_nav_locked?,
          mode: current_user_preferences.vertical_nav_mode
        }
      }
    end
  end

  def update_vertical_nav_mode
    authorize current_user_preferences, :update_vertical_nav?

    mode = params.require(:mode).to_s
    unless VERTICAL_NAV_MODES.include?(mode)
      redirect_back(fallback_location: root_path, alert: 'Invalid vertical navigation behavior')
      return
    end

    current_user_preferences.update_preference(:vertical_nav_mode, mode)

    case mode
    when 'locked_open'
      current_user_preferences.update_preference(:vertical_nav_locked, true)
      current_user_preferences.update_preference(:vertical_nav_open, true)
    when 'closed_unless_opened'
      current_user_preferences.update_preference(:vertical_nav_locked, false)
      current_user_preferences.update_preference(:vertical_nav_open, false)
    end

    respond_to do |format|
      format.html { redirect_back(fallback_location: root_path, notice: 'Navigation preference updated') }
      format.json {
        render json: {
          open: current_user_preferences.vertical_nav_open?,
          locked: current_user_preferences.vertical_nav_locked?,
          mode: current_user_preferences.vertical_nav_mode
        }
      }
    end
  end

  def update_nav_layout
    authorize current_user_preferences, :update_vertical_nav?

    layout = params.require(:nav_layout).to_s
    unless NAV_LAYOUTS.include?(layout)
      redirect_back(fallback_location: root_path, alert: 'Invalid navigation layout')
      return
    end

    current_user_preferences.update_preference(:nav_layout, layout)

    respond_to do |format|
      format.html { redirect_back(fallback_location: root_path, notice: 'Navigation layout updated') }
      format.json { render json: { nav_layout: current_user_preferences.nav_layout } }
    end
  end
  
  private

  def sync_vertical_nav_mode_from_open_and_locked!
    mode = current_user_preferences.vertical_nav_locked? ? 'locked_open' : 'closed_unless_opened'
    current_user_preferences.update_preference(:vertical_nav_mode, mode)
  end
  
  def authenticate_user!
    redirect_unauthenticated_to_login! unless current_person
  end
end

