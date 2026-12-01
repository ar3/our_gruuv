# frozen_string_literal: true

class Organizations::ProtectFlowController < Organizations::OrganizationNamespaceBaseController
  include Organizations::ProtectFlowTeammateFiltering
  include Organizations::HealthNudgeActions

  before_action :require_authentication
  before_action :set_manager_teammate
  before_action :apply_protect_flow_filter_default_if_needed, unless: :protect_flow_self_only?

  def show
    authorize @organization, :protect_flow?

    @protect_flow_self_only = protect_flow_self_only?
    @current_manager_filter = @protect_flow_self_only ? "just_me" : params[:manager_id]
    @available_manager_filter_options = available_protect_flow_manager_filter_options unless @protect_flow_self_only
    load_protect_flow_plan!
    return if @protect_flow_self_only

    stats = HealthNudges::Service.spotlight_stats_from_protect_flow_plan(@plan)
    assign_health_nudge_context!(
      health_object: "protect_flow",
      spotlight_stats: stats,
      people: @plan[:people]
    )
  end

  def nudge
    authorize @organization, :protect_flow?
    if protect_flow_self_only?
      redirect_to organization_protect_flow_path(@organization),
                  alert: "Health nudges are for managers with direct reports."
      return
    end

    load_protect_flow_plan!
    redirect_params = { manager_id: params[:manager_id] }
    redirect_params[:week_start] = params[:week_start] if params[:week_start].present?
    perform_health_nudge!(
      health_object: "protect_flow",
      spotlight_stats: HealthNudges::Service.spotlight_stats_from_protect_flow_plan(@plan),
      employee_entries: HealthNudges::EmployeeEntries.from_protect_flow_people(@plan[:people]),
      people: @plan[:people],
      redirect_path: organization_protect_flow_path(@organization, **redirect_params)
    )
  end

  private

  def protect_flow_self_only?
    return true unless current_company_teammate

    !current_company_teammate.has_direct_reports?
  end

  def load_protect_flow_plan!
    teammates =
      if protect_flow_self_only?
        Array(current_company_teammate)
      else
        filtered_teammates_for_protect_flow.to_a
      end
    store = ProtectFlow::WeekSnapshotStore.for(person: current_person, organization: @organization)
    @plan = ProtectFlow::PlanBuilder.call(
      organization: @organization,
      week_store: store,
      teammates: teammates,
      week_start: params[:week_start].presence,
      viewer: current_company_teammate
    )
  end

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to access Protect Flow.", flash_key: :alert)
  end

  def set_manager_teammate
    @manager_teammate = current_company_teammate
  end

  def health_nudge_manager_filter_viewable?(manager_id)
    protect_flow_manager_viewable?(manager_id)
  end

end
