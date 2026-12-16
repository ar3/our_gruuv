# frozen_string_literal: true

class Organizations::MilestoneIntegrityInboxController < Organizations::OrganizationNamespaceBaseController
  before_action :require_authentication
  after_action :verify_authorized

  def show
    authorize organization, :milestone_integrity_inbox?

    @sections = MilestoneIntegrityInbox::Builder.call(
      organization: organization,
      viewing_teammate: current_company_teammate
    )
  end

  private

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to access this page.", flash_key: :alert)
  end
end
