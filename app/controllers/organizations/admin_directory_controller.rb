# frozen_string_literal: true

class Organizations::AdminDirectoryController < Organizations::OrganizationNamespaceBaseController
  before_action :require_authentication
  after_action :verify_authorized

  def show
    authorize @organization, :show?

    @members = helpers.admin_series_members(@organization).reject { |member| member[:key] == :directory }
  end

  private

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to access Admin.", flash_key: :alert)
  end
end
