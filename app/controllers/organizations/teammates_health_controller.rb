# frozen_string_literal: true

class Organizations::TeammatesHealthController < Organizations::OrganizationNamespaceBaseController
  before_action :require_authentication
  after_action :verify_authorized

  def index
    authorize @organization, :teammates_health?
    @overview = TeammatesHealth::Overview.call(organization: @organization)
  end

  private

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to access this page.", flash_key: :alert)
  end
end
