# frozen_string_literal: true

class AssignmentsQuery
  SORT_FIELDS = %w[department_and_title title company outcomes abilities].freeze
  DEFAULT_SORT_FIELD = "department_and_title"
  MEMBERSHIP_FILTERS = %w[all current possible].freeze
  VIEW_STYLES = %w[table quick_view].freeze
  DEFAULT_VIEW_STYLE = "table"
  SPOTLIGHTS = %w[by_department none].freeze

  LEGACY_SORT_MAP = {
    "title_desc" => %w[title desc],
    "company_desc" => %w[company desc],
    "outcomes" => %w[outcomes desc],
    "outcomes_desc" => %w[outcomes asc],
    "abilities" => %w[abilities desc],
    "abilities_desc" => %w[abilities asc]
  }.freeze

  attr_reader :organization, :params, :current_person, :current_teammate, :policy_scope

  def initialize(organization, params = {}, current_person: nil, current_teammate: nil, policy_scope: nil)
    @organization = organization
    @params = params
    @current_person = current_person
    @current_teammate = current_teammate
    @policy_scope = policy_scope
  end

  def call
    assignments = base_scope
    assignments = assignments.unarchived unless show_archived?
    assignments = filter_by_organizations(assignments)
    assignments = filter_by_membership(assignments)
    assignments = filter_by_outcomes(assignments)
    assignments = filter_by_abilities(assignments)
    assignments = filter_by_connections(assignments)
    assignments = filter_by_major_version(assignments)
    assignments = apply_sort(assignments)
    assignments
  end

  def current_filters
    filters = {}
    filters[:show_archived] = true if show_archived?
    if params[:departments].present?
      department_ids = params[:departments].to_s.split(",").map(&:strip).reject(&:blank?)
      filters[:departments] = department_ids
    end
    filters[:membership] = current_membership if current_membership != "all"
    filters[:outcomes_filter] = params[:outcomes_filter] if params[:outcomes_filter].present? && params[:outcomes_filter] != "all"
    filters[:abilities_filter] = params[:abilities_filter] if params[:abilities_filter].present? && params[:abilities_filter] != "all"
    filters[:connections_filter] = params[:connections_filter] if params[:connections_filter].present? && params[:connections_filter] != "all"
    filters[:major_version] = params[:major_version] if params[:major_version].present?
    filters
  end

  def show_archived?
    params[:show_archived].present? && params[:show_archived].to_s == "1"
  end

  def current_membership
    value = params[:membership].to_s
    MEMBERSHIP_FILTERS.include?(value) ? value : "all"
  end

  def current_sort
    current_sort_field
  end

  def current_sort_field
    sort_field_and_direction.first
  end

  def current_direction
    sort_field_and_direction.last
  end

  def current_view
    value = params[:view].to_s
    VIEW_STYLES.include?(value) ? value : DEFAULT_VIEW_STYLE
  end

  def current_spotlight
    value = params[:spotlight].to_s
    SPOTLIGHTS.include?(value) ? value : "by_department"
  end

  def has_active_filters?
    current_filters.any?
  end

  private

  def base_scope
    @base_scope ||= begin
      scope = policy_scope || Assignment.all
      scope.where(company: organization).includes(
        :assignment_outcomes,
        :published_external_reference,
        :draft_external_reference,
        :abilities,
        assignment_abilities: :ability,
        position_assignments: { position: [:title, :position_level] }
      )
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
    %w[outcomes abilities].include?(field) ? "desc" : "asc"
  end

  def filter_by_membership(assignments)
    case current_membership
    when "current"
      filter_to_ids(assignments, held_assignment_ids)
    when "possible"
      filter_to_ids(assignments, possible_assignment_ids)
    else
      assignments
    end
  end

  def filter_to_ids(assignments, ids)
    return assignments.none if ids.empty?

    assignments.where(id: ids)
  end

  def held_assignment_ids
    return [] if current_teammate.blank?

    @held_assignment_ids ||= current_teammate.active_assignments.pluck(:id)
  end

  def possible_assignment_ids
    return [] if current_teammate.blank?

    @possible_assignment_ids ||= begin
      position_ids = membership_position_ids
      position_assignment_ids =
        if position_ids.any?
          PositionAssignment.where(position_id: position_ids).pluck(:assignment_id)
        else
          []
        end
      (held_assignment_ids + position_assignment_ids).uniq
    end
  end

  def membership_position_ids
    ids = []
    current_position = current_teammate.employment_tenures.active.find_by(company: organization)&.position
    ids << current_position.id if current_position
    ids << current_teammate.next_goal_position_id if current_teammate.next_goal_position_id.present?
    ids.uniq
  end

  def filter_by_organizations(assignments)
    return assignments unless params[:departments].present?

    department_params = params[:departments].to_s.split(",").map(&:strip).reject(&:blank?)
    return assignments if department_params.empty?

    has_none = department_params.include?("none") || department_params.include?("")
    department_ids = department_params.reject { |p| p == "none" || p == "" }.map(&:to_i).reject(&:zero?)

    conditions = []

    if has_none
      none_condition = assignments.arel_table[:company_id].eq(organization.id)
        .and(assignments.arel_table[:department_id].eq(nil))
      conditions << none_condition
    end

    if department_ids.any?
      conditions << assignments.arel_table[:department_id].in(department_ids)
    end

    if conditions.any?
      combined_condition = conditions.reduce(:or)
      assignments.where(combined_condition)
    else
      assignments
    end
  end

  def filter_by_outcomes(assignments)
    case params[:outcomes_filter]
    when "with"
      assignments.joins(:assignment_outcomes).distinct
    when "without"
      assignments.left_joins(:assignment_outcomes)
                 .where(assignment_outcomes: { id: nil })
    else
      assignments
    end
  end

  def filter_by_abilities(assignments)
    case params[:abilities_filter]
    when "with"
      assignments.joins(:assignment_abilities).distinct
    when "without"
      assignments.left_joins(:assignment_abilities)
                 .where(assignment_abilities: { id: nil })
    else
      assignments
    end
  end

  def filter_by_connections(assignments)
    case params[:connections_filter]
    when "with"
      assignments.where(<<~SQL.squish)
        EXISTS (
          SELECT 1 FROM assignment_supply_relationships
          WHERE supplier_assignment_id = assignments.id
             OR consumer_assignment_id = assignments.id
        )
      SQL
    when "without"
      assignments.where(<<~SQL.squish)
        NOT EXISTS (
          SELECT 1 FROM assignment_supply_relationships
          WHERE supplier_assignment_id = assignments.id
             OR consumer_assignment_id = assignments.id
        )
      SQL
    else
      assignments
    end
  end

  def filter_by_major_version(assignments)
    return assignments unless params[:major_version].present?

    major_version = params[:major_version].to_i
    assignments.where("semantic_version LIKE ?", "#{major_version}.%")
  end

  def apply_sort(assignments)
    using_distinct = assignments.to_sql.include?("DISTINCT")
    field = current_sort_field
    descending = current_direction == "desc"
    dir_sql = descending ? "DESC" : "ASC"

    case field
    when "department_and_title"
      if using_distinct
        assignments.reorder(Arel.sql("assignments.title #{dir_sql}"))
      else
        assignments.left_joins(:department)
                   .order(Arel.sql("COALESCE(departments.name, '') #{dir_sql}"), Arel.sql("assignments.title #{dir_sql}"))
      end
    when "title"
      assignments.order(Arel.sql("assignments.title #{dir_sql}"))
    when "company"
      if using_distinct
        assignments.reorder(Arel.sql("assignments.title #{dir_sql}"))
      else
        assignments.joins(:company).order(Arel.sql("organizations.display_name #{dir_sql}"))
      end
    when "outcomes"
      assignments.left_joins(:assignment_outcomes)
                 .group("assignments.id")
                 .order(Arel.sql("COUNT(assignment_outcomes.id) #{dir_sql}"))
    when "abilities"
      assignments.left_joins(:assignment_abilities)
                 .group("assignments.id")
                 .order(Arel.sql("COUNT(assignment_abilities.id) #{dir_sql}"))
    else
      assignments
    end
  end
end
