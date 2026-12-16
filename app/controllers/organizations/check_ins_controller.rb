# frozen_string_literal: true

class Organizations::CheckInsController < Organizations::OrganizationNamespaceBaseController
  before_action :require_authentication
  after_action :verify_authorized

  def index
    authorize current_company_teammate, :view_check_ins?, policy_class: CompanyTeammatePolicy

    result = CheckIns::ResponsibleList.call(
      organization: @organization,
      viewer_teammate: current_company_teammate,
      viewer_person: current_person,
      health: params[:health],
      teammate_id: params[:teammate_id],
      kind: params[:kind]
    )

    @spotlight_stats = result[:spotlight_stats]
    @health_filter = result[:health]
    @teammate_filter = result[:teammate_id]
    @kind_filter = result[:kind]
    @people_for_filter = result[:people]
    @all_rows = result[:rows]
    @filtered_count = result[:filtered_rows].size
    page = params[:page] || 1
    @pagy = Pagy.new(count: @filtered_count, page: page, items: 25)
    offset = (@pagy.page - 1) * @pagy.items
    @rows = result[:filtered_rows].slice(offset, @pagy.items) || []
  end

  private

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to access Check-ins.", flash_key: :alert)
  end
end
