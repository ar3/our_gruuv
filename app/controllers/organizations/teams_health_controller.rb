# frozen_string_literal: true

class Organizations::TeamsHealthController < Organizations::OrganizationNamespaceBaseController
  before_action :require_authentication
  after_action :verify_authorized

  def index
    authorize @organization, :teams_health?
    @team_types = TeamsHealth::Overview.normalize_team_types(params[:team_types])
    @overview = TeamsHealth::Overview.new(
      organization: @organization,
      team_types: @team_types
    ).call
  end

  private

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to access this page.", flash_key: :alert)
  end
end
