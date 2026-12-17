# frozen_string_literal: true

class Organizations::KudosPointsCenterController < Organizations::OrganizationNamespaceBaseController
  before_action :require_authentication
  after_action :verify_authorized

  def show
    authorize :kudos, :view_dashboard?

    @members = helpers.kudos_center_series_members(@organization).reject { |member| member[:key] == :directory }
  end

  private

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to access the points Center.", flash_key: :alert)
  end
end
