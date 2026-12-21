# frozen_string_literal: true

class CompanyTeammatesQuery
  SORT_FIELDS = %w[name status organization employment_date milestone_level].freeze
  DEFAULT_SORT_FIELD = "name"
  VIEW_STYLES = %w[
    table cards list start_page managers_view check_in_status vertical_hierarchy ability_milestones
  ].freeze
  SPOTLIGHTS = %w[
    teammates_overview teammate_tenures employee_locations manager_distribution
    employee_health_overview manager_lite manager_overview ability_coverage none
  ].freeze

  # Only combined keys that are not also valid SORT_FIELDS. Bare field names
  # (status, organization, employment_date) use default_direction_for + params[:direction].
  LEGACY_SORT_MAP = {
    "name_asc" => %w[name asc],
    "name_desc" => %w[name desc]
  }.freeze

  attr_reader :organization, :params, :current_person

  def initialize(organization, params = {}, current_person: nil)
    @organization = organization
    @params = params
    @current_person = current_person
  end

  def call
    teammates = base_scope
    teammates = filter_by_organization(teammates)
    teammates = filter_by_permissions(teammates)
    teammates = filter_by_manager_relationship(teammates)
    teammates = filter_by_department(teammates)
    teammates = filter_by_ability(teammates)
    teammates = apply_sort(teammates)
    # Ensure distinct to avoid duplicates from joins (e.g., manager filter).
    # milestone_level sort uses a 1:1 grouped LEFT JOIN and ORDER BY on joined columns,
    # which cannot be combined with SELECT DISTINCT teammates.* in Postgres.
    current_sort_field == "milestone_level" ? teammates : teammates.distinct
  end

  def call_with_status_filter
    teammates = call
    filter_by_status(teammates)
  end

  def current_filters
    filters = {}
    # Expand status shortcuts to granular statuses for checkbox display
    if params[:status].present?
      statuses = Array(params[:status])
      expanded_statuses = expand_status_shortcuts(statuses)
      filters[:status] = expanded_statuses.uniq
    end
    filters[:organization_id] = params[:organization_id] if params[:organization_id].present?
    filters[:permission] = params[:permission] if params[:permission].present?
    # Handle both single manager_teammate_id and manager_teammate_id[] array
    if params[:manager_teammate_id].present?
      manager_teammate_ids = Array(params[:manager_teammate_id])
      filters[:manager_teammate_id] = manager_teammate_ids.map(&:to_s)
    end
    # Handle department_id[] array
    if params[:department_id].present?
      department_ids = Array(params[:department_id])
      filters[:department_id] = department_ids.map(&:to_s)
    end
    if params[:ability_id].present?
      filters[:ability_id] = params[:ability_id].to_s
      min_level = params[:min_milestone_level].to_i
      filters[:min_milestone_level] = min_level.between?(1, 5) ? min_level.to_s : "1"
    end
    filters
  end

  def current_sort_field
    sort_field_and_direction.first
  end

  def current_direction
    sort_field_and_direction.last
  end

  def current_sort
    current_sort_field
  end

  def current_view
    # Prioritize display over view, but fall back if display is empty
    view = if params[:display].present?
      params[:display]
    elsif params[:view].present?
      params[:view]
    else
      "list"
    end
    # Legacy employees Check-ins Health Style 2 removed; fall back to list
    view == "check_ins_health" ? "list" : view
  end

  def current_spotlight
    value = params[:spotlight].to_s
    return "teammates_overview" if value == "check_ins_health"
    return value if SPOTLIGHTS.include?(value)

    "teammates_overview"
  end

  def has_active_filters?
    # Check if any filter has a value (even empty string counts as an active filter for UI state)
    current_filters.any?
  end

  def filter_by_status(teammates)
    return teammates unless params[:status].present?

    statuses = Array(params[:status])
    return teammates if statuses.empty?

    # Separate shortcuts from granular statuses
    shortcuts = statuses.select { |s| ["active", "terminated", "all_employed"].include?(s.to_s) }
    granular_statuses = statuses - shortcuts

    # Apply database-level filters for shortcuts (more efficient)
    if shortcuts.include?("active")
      teammates = teammates.where.not(first_employed_at: nil).where(last_terminated_at: nil)
    end

    if shortcuts.include?("all_employed")
      teammates = teammates.where.not(first_employed_at: nil)
    end

    if shortcuts.include?("terminated")
      teammates = teammates.where.not(last_terminated_at: nil)
    end

    # If we have granular statuses, also filter by those using TeammateStatus
    # (These might be redundant if shortcuts cover them, but handle for completeness)
    if granular_statuses.any?
      teammates.select do |teammate|
        status = TeammateStatus.new(teammate).status
        granular_statuses.include?(status.to_s)
      end
    else
      teammates
    end
  end

  private

  def expand_status_shortcuts(statuses)
    expanded = []
    statuses.each do |status|
      case status.to_s
      when "active"
        expanded.concat(["assigned_employee", "unassigned_employee"])
      when "all_employed"
        expanded.concat(["assigned_employee", "unassigned_employee", "terminated"])
      when "terminated"
        expanded << "terminated"
      else
        # Keep granular statuses as-is
        expanded << status.to_s
      end
    end
    expanded.uniq
  end

  def base_scope
    CompanyTeammate.for_organization_hierarchy(organization)
                   .includes(:person, :employment_tenures, :organization)
  end

  def filter_by_organization(teammates)
    return teammates unless params[:organization_id].present?

    org_id = params[:organization_id].to_i
    organization = Organization.find(org_id)
    teammates.where(organization: organization.self_and_descendants)
  end

  def filter_by_permissions(teammates)
    return teammates unless params[:permission].present?

    permissions = Array(params[:permission])
    return teammates if permissions.empty?

    filtered_teammates = teammates

    permissions.each do |permission|
      case permission
      when "employment_mgmt"
        filtered_teammates = filtered_teammates.where(can_manage_employment: true)
      when "employment_create"
        filtered_teammates = filtered_teammates.where(can_create_employment: true)
      when "maap_mgmt"
        filtered_teammates = filtered_teammates.where(can_manage_maap: true)
      when "customize_company"
        filtered_teammates = filtered_teammates.where(can_customize_company: true)
      when "kudos_rewards"
        filtered_teammates = filtered_teammates.where(can_manage_kudos_rewards: true)
      when "billing"
        filtered_teammates = filtered_teammates.where(can_manage_billing: true)
      end
    end

    filtered_teammates
  end

  def filter_by_manager_relationship(teammates)
    return teammates unless params[:manager_teammate_id].present?

    manager_teammate_ids = Array(params[:manager_teammate_id]).map(&:to_i).reject(&:zero?)
    return teammates if manager_teammate_ids.empty?

    # Filter to only direct reports based on active employment tenure manager relationships
    teammates.joins(:employment_tenures)
             .where(employment_tenures: { manager_teammate_id: manager_teammate_ids, ended_at: nil })
             .distinct
  end

  def filter_by_department(teammates)
    return teammates unless params[:department_id].present?

    department_ids = Array(params[:department_id]).map(&:to_i).reject(&:zero?)
    return teammates if department_ids.empty?

    # Get all department organizations and their descendants
    department_orgs = Organization.where(id: department_ids)
    all_org_ids = department_orgs.flat_map { |dept| dept.self_and_descendants.map(&:id) }.uniq

    # Filter teammates where organization is in the department hierarchy
    teammates.where(organization_id: all_org_ids)
  end

  def filter_by_ability(teammates)
    return teammates unless params[:ability_id].present?

    ability_id = params[:ability_id].to_i
    return teammates if ability_id.zero?

    min_level = params[:min_milestone_level].to_i
    min_level = 1 unless min_level.between?(1, 5)

    holder_ids = TeammateMilestone
      .where(ability_id: ability_id)
      .where("milestone_level >= ?", min_level)
      .select(:teammate_id)

    teammates.where(id: holder_ids)
  end

  def sort_field_and_direction
    @sort_field_and_direction ||= begin
      raw = params[:sort].to_s
      if LEGACY_SORT_MAP.key?(raw)
        LEGACY_SORT_MAP[raw]
      else
        field = SORT_FIELDS.include?(raw) ? raw : DEFAULT_SORT_FIELD
        direction = params[:direction].to_s
        direction = default_direction_for(field) unless %w[asc desc].include?(direction)
        [field, direction]
      end
    end
  end

  def default_direction_for(field)
    case field
    when "employment_date", "milestone_level" then "desc"
    else "asc"
    end
  end

  def apply_sort(teammates)
    field = current_sort_field
    descending = current_direction == "desc"
    dir_sql = descending ? "DESC" : "ASC"

    case field
    when "milestone_level"
      ability_id = params[:ability_id].to_i
      if ability_id.positive?
        join_sql = ActiveRecord::Base.sanitize_sql_array([
          "LEFT JOIN (SELECT teammate_id, MAX(milestone_level) AS max_milestone_level, MAX(attained_at) AS max_attained_at " \
          "FROM teammate_milestones WHERE ability_id = ? GROUP BY teammate_id) ability_ms " \
          "ON ability_ms.teammate_id = teammates.id",
          ability_id
        ])
        teammates.joins(:person)
                 .joins(join_sql)
                 .order(Arel.sql("ability_ms.max_milestone_level #{dir_sql} NULLS LAST, ability_ms.max_attained_at DESC NULLS LAST, people.last_name ASC, people.first_name ASC"))
      else
        teammates.joins(:person).order(Arel.sql("people.last_name #{dir_sql}, people.first_name #{dir_sql}"))
      end
    when "name"
      teammates.joins(:person).order(Arel.sql("people.last_name #{dir_sql}, people.first_name #{dir_sql}"))
    when "status"
      # Sort by status in meaningful order: assigned_employee, unassigned_employee, huddler, follower, terminated
      order_expr = if descending
        Arel.sql("CASE
          WHEN last_terminated_at IS NOT NULL THEN 1
          WHEN first_employed_at IS NOT NULL AND last_terminated_at IS NULL THEN 5
          WHEN first_employed_at IS NULL AND last_terminated_at IS NULL THEN 3
          ELSE 2
        END")
      else
        Arel.sql("CASE
          WHEN last_terminated_at IS NOT NULL THEN 5
          WHEN first_employed_at IS NOT NULL AND last_terminated_at IS NULL THEN 1
          WHEN first_employed_at IS NULL AND last_terminated_at IS NULL THEN 3
          ELSE 4
        END")
      end
      teammates.joins(:person).order(order_expr, "people.last_name ASC, people.first_name ASC")
    when "organization"
      teammates.joins(:organization, :person)
               .order(Arel.sql("organizations.name #{dir_sql}, people.last_name ASC, people.first_name ASC"))
    when "employment_date"
      teammates.joins(:person)
               .order(Arel.sql("first_employed_at #{dir_sql} NULLS LAST, people.last_name ASC, people.first_name ASC"))
    else
      teammates.joins(:person).order("people.last_name ASC, people.first_name ASC")
    end
  end
end
