# frozen_string_literal: true

class Organizations::MaapCleanupInboxController < Organizations::OrganizationNamespaceBaseController
  before_action :require_authentication
  after_action :verify_authorized

  def show
    authorize @organization, :maap_cleanup_inbox?

    @sections = MaapCleanupInbox::Builder.call(
      organization: @organization,
      viewing_teammate: current_company_teammate,
      expanded_subtype_keys: Array(params[:expand])
    )
    @total_outstanding = @sections.sum { |section| section.subtypes.sum(&:count) }
  end

  def acknowledge_required_assignments
    authorize @organization, :maap_cleanup_inbox?

    teammate = CompanyTeammate.find_by(id: params[:teammate_id], organization: @organization)
    unless teammate && day_to_day_allowed_for?(teammate)
      redirect_to organization_maap_cleanup_inbox_path(@organization, expand: expanded_subtype_keys),
                  alert: "You cannot mark known-for-now for this person."
      return
    end

    revisit_on = parse_revisit_on(params[:revisit_on])
    if revisit_on.nil? || revisit_on < Date.current
      redirect_to organization_maap_cleanup_inbox_path(@organization, expand: expanded_subtype_keys),
                  alert: "Choose a revisit date that is today or later."
      return
    end

    gaps = RequiredAssignmentGaps.for(teammate: teammate, organization: @organization)
    gaps.set_known_for_now_for_missing!(
      revisit_on: revisit_on,
      acknowledged_by: current_company_teammate
    )
    redirect_to organization_maap_cleanup_inbox_path(@organization, expand: expanded_subtype_keys),
                notice: "Known for now: #{teammate.person.casual_name} is not taking on all required Assignments. OG will revisit on #{revisit_on.strftime('%B %d, %Y')}."
  rescue ArgumentError
    redirect_to organization_maap_cleanup_inbox_path(@organization, expand: expanded_subtype_keys),
                alert: "There are no missing required Assignments to mark known for now."
  rescue ActiveRecord::RecordInvalid
    redirect_to organization_maap_cleanup_inbox_path(@organization, expand: expanded_subtype_keys),
                alert: "Choose a revisit date that is today or later."
  end

  private

  def expanded_subtype_keys
    Array(params[:expand]).presence || ["missing_required_assignments"]
  end

  def parse_revisit_on(value)
    return if value.blank?

    Date.parse(value.to_s)
  rescue ArgumentError, TypeError
    nil
  end

  def day_to_day_allowed_for?(teammate)
    has_manage_employment = policy(@organization).manage_employment?
    if current_company_teammate == teammate
      has_manage_employment
    else
      current_company_teammate&.in_managerial_hierarchy_of?(teammate) || has_manage_employment
    end
  end

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to access this page.", flash_key: :alert)
  end
end
