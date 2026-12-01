class Organizations::GoalsHealthController < Organizations::OrganizationNamespaceBaseController
  include Organizations::HealthNudgeActions

  before_action :require_authentication
  after_action :verify_authorized

  def index
    authorize @organization, :goals_health?
    apply_filter_default_if_needed

    data = goals_health_spotlight_service.rows_and_spotlight_for(params[:manager_id])
    all_rows = data[:rows]
    @spotlight_stats = data[:spotlight_stats]

    @pagy = Pagy.new(count: all_rows.count, page: params[:page] || 1, items: 25)
    @employee_rows = all_rows[@pagy.offset, @pagy.items]
    @current_manager_filter = params[:manager_id]
    @available_manager_filter_options = goals_health_spotlight_service.available_manager_filter_options
    entries = HealthNudges::EmployeeEntries.from_goals_rows(all_rows)
    people = HealthNudges::PeopleFromEntries.call(entries: entries, health_object: "goals_health")
    assign_health_nudge_context!(
      health_object: "goals_health",
      spotlight_stats: @spotlight_stats,
      people: people
    )
  end

  def nudge
    authorize @organization, :goals_health?
    apply_filter_default_if_needed

    data = goals_health_spotlight_service.rows_and_spotlight_for(params[:manager_id])
    entries = HealthNudges::EmployeeEntries.from_goals_rows(data[:rows])
    perform_health_nudge!(
      health_object: "goals_health",
      spotlight_stats: data[:spotlight_stats],
      employee_entries: entries,
      people: HealthNudges::PeopleFromEntries.call(entries: entries, health_object: "goals_health"),
      redirect_path: organization_goals_health_path(@organization, manager_id: params[:manager_id])
    )
  end

  def export
    authorize @organization, :goals_health?
    apply_filter_default_if_needed
    teammates = goals_health_spotlight_service.filtered_teammates(params[:manager_id]).to_a
    visible_goals_by_teammate = build_visible_goals_by_teammate(teammates)
    bucket_lookup = Goals::HealthGoalBucketLookup.load_for_goal_ids(visible_goals_by_teammate.values.flatten.map(&:id))
    csv_content = GoalsHealthGoalsCsvBuilder.new(@organization, visible_goals_by_teammate, bucket_lookup: bucket_lookup).call
    filename = "goals_#{Time.current.strftime('%Y%m%d_%H%M%S')}.csv"
    send_data csv_content, filename: filename, type: "text/csv", disposition: "attachment"
  end

  def export_employee_summary
    authorize @organization, :goals_health?
    apply_filter_default_if_needed
    teammates = goals_health_spotlight_service.filtered_teammates(params[:manager_id]).to_a
    aggregate_goals_by_teammate = goals_health_spotlight_service.build_aggregate_goals_by_teammate(teammates)
    csv_content = GoalsHealthEmployeeSummaryCsvBuilder.new(
      aggregate_goals_by_teammate,
      organization: @organization
    ).call
    filename = "employee_goals_summary_#{Time.current.strftime('%Y%m%d_%H%M%S')}.csv"
    send_data csv_content, filename: filename, type: "text/csv", disposition: "attachment"
  end

  def refresh_all
    authorize @organization, :goals_health?
    apply_filter_default_if_needed

    teammate_ids = goals_health_spotlight_service.filtered_teammate_ids(params[:manager_id])
    teammate_ids.each { |teammate_id| EngagementHealth.schedule_refresh_for(teammate_id) }

    redirect_to organization_goals_health_path(@organization, manager_id: params[:manager_id]),
                notice: "Gruuv Health refresh queued for #{teammate_ids.size} teammate#{'s' if teammate_ids.size != 1}."
  end

  private

  def goals_health_spotlight_service
    @goals_health_spotlight_service ||= GoalsHealthSpotlightService.new(
      organization: @organization,
      current_person: current_person,
      current_company_teammate: current_company_teammate,
      manage_employment: policy(@organization).manage_employment?
    )
  end

  def apply_filter_default_if_needed
    return if params[:manager_id].present?

    params[:manager_id] = goals_health_spotlight_service.default_manager_filter_value
  end

  def health_nudge_manager_filter_viewable?(manager_id)
    goals_health_spotlight_service.manager_filter_viewable?(manager_id)
  end

  def build_visible_goals_by_teammate(teammates)
    teammate_ids = teammates.map(&:id)
    goals = policy_scope(Goal)
      .where(owner_type: "CompanyTeammate", owner_id: teammate_ids, deleted_at: nil)
      .includes(:goal_check_ins, creator: :person)
      .to_a

    goals_by_teammate_id = goals.group_by(&:owner_id)
    teammates.each_with_object({}) do |teammate, hash|
      hash[teammate] = Array(goals_by_teammate_id[teammate.id]).select { |goal| goal.can_be_viewed_by?(current_person) }
    end
  end

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to access this page.", flash_key: :alert)
  end
end
