# frozen_string_literal: true

class Organizations::InboxesController < Organizations::OrganizationNamespaceBaseController
  before_action :require_authentication
  after_action :verify_authorized

  def show
    authorize @organization, :inboxes?

    @members = helpers.inbox_series_members(@organization).reject { |member| member[:key] == :all }
  end

  private

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to access Inboxes.", flash_key: :alert)
  end
end
