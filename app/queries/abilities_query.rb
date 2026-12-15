# frozen_string_literal: true

class AbilitiesQuery
  SORT_FIELDS = %w[department_and_name name milestones created_at version].freeze
  DEFAULT_SORT_FIELD = "department_and_name"
  ATTAINED_FILTERS = %w[all me].freeze
  REQUIRED_FOR_FILTERS = %w[all current current_and_future].freeze
  VIEW_STYLES = %w[quick_view table cards list].freeze
  DEFAULT_VIEW_STYLE = "quick_view"
  SPOTLIGHTS = %w[by_department ability_overview most_popular recently_created high_activity none].freeze

  LEGACY_SORT_MAP = {
    "milestones" => %w[milestones desc],
    "milestones_desc" => %w[milestones asc],
    "created_at" => %w[created_at desc],
    "created_at_asc" => %w[created_at asc]
  }.freeze

  attr_reader :organization, :params, :current_teammate, :policy_scope

  def initialize(organization, params = {}, current_teammate: nil, policy_scope: nil)
    @organization = organization
    @params = params
    @current_teammate = current_teammate
    @policy_scope = policy_scope
  end

  def call
    abilities = base_scope
    abilities = abilities.unarchived unless show_archived?
    abilities = filter_by_name(abilities)
    abilities = filter_by_department(abilities)
    abilities = filter_by_milestone_status(abilities)
    abilities = filter_by_major_version(abilities)
    abilities = filter_by_attained(abilities)
    abilities = filter_by_required_for(abilities)
    abilities = apply_sort(abilities)
    abilities
  end

  def current_filters
    filters = {}
    filters[:show_archived] = true if show_archived?
    filters[:name] = params[:name] if params[:name].present?
    filters[:department_id] = params[:department_id] if params[:department_id].present?
    filters[:milestone_status] = Array(params[:milestone_status]).reject(&:blank?) if params[:milestone_status].present?
    filters[:major_version] = params[:major_version] if params[:major_version].present?
    filters[:attained] = current_attained if current_attained != "all"
    filters[:required_for] = current_required_for if current_required_for != "all"
    filters
  end

  def show_archived?
    params[:show_archived].present? && params[:show_archived].to_s == "1"
  end

  def current_attained
    value = params[:attained].to_s
    ATTAINED_FILTERS.include?(value) ? value : "all"
  end

  def current_required_for
    value = params[:required_for].to_s
    REQUIRED_FOR_FILTERS.include?(value) ? value : "all"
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
    value = params[:view].to_s
    VIEW_STYLES.include?(value) ? value : DEFAULT_VIEW_STYLE
  end

  def current_spotlight
    value = params[:spotlight].to_s
    SPOTLIGHTS.include?(value) ? value : "by_department"
  end

  private

  def base_scope
    @base_scope ||= begin
      scope = policy_scope || Ability.all
      scope.for_company(organization).includes(:department)
    end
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
    when "milestones", "created_at" then "desc"
    else "asc"
    end
  end

  def filter_by_name(abilities)
    return abilities if params[:name].blank?

    abilities.where("abilities.name ILIKE ?", "%#{params[:name]}%")
  end

  def filter_by_department(abilities)
    return abilities if params[:department_id].blank?

    if params[:department_id].to_s == "none"
      abilities.where(department_id: nil)
    else
      abilities.where(department_id: params[:department_id])
    end
  end

  def filter_by_milestone_status(abilities)
    return abilities if params[:milestone_status].blank?

    milestone_statuses = Array(params[:milestone_status]).map(&:to_s)
    if milestone_statuses.include?("with_milestones")
      abilities.where(id: TeammateMilestone.select(:ability_id))
    elsif milestone_statuses.include?("without_milestones")
      abilities.left_joins(:teammate_milestones).where(teammate_milestones: { id: nil })
    elsif milestone_statuses.include?("high_activity")
      abilities.joins(:teammate_milestones).group("abilities.id").having("COUNT(teammate_milestones.id) > 5")
    else
      abilities
    end
  end

  def filter_by_major_version(abilities)
    return abilities if params[:major_version].blank?

    major_version = params[:major_version].to_i
    abilities.where("semantic_version LIKE ?", "#{major_version}.%")
  end

  def filter_by_attained(abilities)
    return abilities unless current_attained == "me"
    return abilities.none if current_teammate.blank?

    abilities.where(
      id: TeammateMilestone.where(teammate_id: current_teammate.id).select(:ability_id)
    )
  end

  def filter_by_required_for(abilities)
    return abilities if current_required_for == "all"

    ids = required_ability_ids_for(current_required_for)
    return abilities.none if ids.empty?

    abilities.where(id: ids)
  end

  def required_ability_ids_for(mode)
    return [] if current_teammate.blank?

    positions = []
    current_position = current_teammate.employment_tenures.active.find_by(company: organization)&.position
    positions << current_position if current_position
    if mode == "current_and_future" && current_teammate.next_goal_position.present?
      positions << current_teammate.next_goal_position
    end

    positions.uniq.flat_map do |position|
      MyGrowthAbilityMilestoneRows.structured_requirements_by_ability_id(position).keys
    end.uniq
  end

  def apply_sort(abilities)
    field = current_sort_field
    descending = current_direction == "desc"
    dir_sql = descending ? "DESC" : "ASC"

    case field
    when "name"
      abilities.order(Arel.sql("abilities.name #{dir_sql}"))
    when "department_and_name"
      abilities.left_joins(:department)
               .order(Arel.sql("COALESCE(departments.name, '') #{dir_sql}"), Arel.sql("abilities.name #{dir_sql}"))
    when "milestones"
      abilities.left_joins(:teammate_milestones)
               .group("abilities.id")
               .order(Arel.sql("COUNT(teammate_milestones.id) #{dir_sql}"))
    when "created_at"
      abilities.order(Arel.sql("abilities.created_at #{dir_sql}"))
    when "version"
      abilities.order(Arel.sql("abilities.semantic_version #{dir_sql}"))
    else
      abilities
    end
  end
end
