# frozen_string_literal: true

class Organizations::CheckInsPerformanceController < Organizations::OrganizationNamespaceBaseController
  include Organizations::CheckInsHealthTeammateFiltering

  before_action :require_authentication
  after_action :verify_authorized

  def index
    authorize @organization, :check_ins_health?
    apply_filter_default_if_needed
    page = params[:page] || 1
    data = check_ins_health_spotlight_service.paginated_index_data(
      params[:manager_id],
      page: page,
      items: 25
    )
    teammates = data.fetch(:rows).map { |row| row.fetch(:teammate) }
    @pagy = Pagy.new(count: data.fetch(:total_count), page: page, items: 25)
    @rows = CheckInsPerformance::RowsBuilder.new(organization: @organization, teammates: teammates).call
    @current_manager_filter = params[:manager_id]
    @available_manager_filter_options = check_ins_health_spotlight_service.available_manager_filter_options
  end

  def export
    authorize @organization, :check_ins_health?
    apply_filter_default_if_needed
    teammates = check_ins_health_spotlight_service.filtered_teammates(params[:manager_id]).to_a
    csv_content = CheckInsPerformance::CsvBuilder.new(organization: @organization, teammates: teammates).call
    filename = "check_ins_performance_#{Time.current.strftime('%Y%m%d_%H%M%S')}.csv"
    send_data csv_content,
              filename: filename,
              type: "text/csv",
              disposition: "attachment"
  end

  private

  def check_ins_health_spotlight_service
    @check_ins_health_spotlight_service ||= CheckInsHealthSpotlightService.new(
      organization: @organization,
      current_person: current_person,
      current_company_teammate: current_company_teammate,
      manage_employment: policy(@organization).manage_employment?
    )
  end

  def require_authentication
    unless current_person
      redirect_unauthenticated_to_login!(message: "Please log in to access this page.", flash_key: :alert)
    end
  end
end
