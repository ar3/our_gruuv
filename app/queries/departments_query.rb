# frozen_string_literal: true

class DepartmentsQuery
  SORT_FIELDS = %w[name created_at].freeze
  DEFAULT_SORT_FIELD = "name"
  VIEW_STYLES = %w[quick_view tree].freeze
  DEFAULT_VIEW_STYLE = "quick_view"
  SPOTLIGHTS = %w[recently_created none].freeze

  attr_reader :organization, :params

  def initialize(organization, params = {})
    @organization = organization
    @params = params
  end

  def call
    departments
  end

  def departments
    @departments ||= load_departments
  end

  def hierarchy_tree
    visible = departments.index_by(&:id)
    roots = departments.select { |department| root_in_visible_set?(department, visible) }
    sort_siblings(roots).map { |department| build_node(department, visible) }
  end

  def current_filters
    filters = {}
    filters[:name] = params[:name] if params[:name].present?
    filters[:show_archived] = true if show_archived?
    filters
  end

  def show_archived?
    params[:show_archived].to_s == "1"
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
    SPOTLIGHTS.include?(value) ? value : "none"
  end

  def has_active_filters?
    current_filters.any?
  end

  def spotlight_stats
    created_last_30 = departments.count { |department| department.created_at && department.created_at >= 30.days.ago }
    {
      total: departments.size,
      created_last_30_days: created_last_30,
      recent_departments: departments.select { |department| department.created_at && department.created_at >= 30.days.ago }
        .sort_by { |department| department.created_at || Time.at(0) }
        .reverse
        .first(5)
    }
  end

  private

  def company
    organization.root_company || organization
  end

  def load_departments
    scope = Department.for_company(company)
    scope = scope.active unless show_archived?
    matched = scope.to_a
    matched = filter_by_name(matched)
    include_ancestors(matched)
  end

  def filter_by_name(departments)
    needle = params[:name].to_s.strip.downcase
    return departments if needle.blank?

    departments.select { |department| department.name.to_s.downcase.include?(needle) }
  end

  def include_ancestors(matched)
    return matched if matched.empty? || params[:name].to_s.strip.blank?

    by_id = Department.for_company(company).then { |scope| show_archived? ? scope : scope.active }.index_by(&:id)
    found = matched.index_by(&:id)
    matched.each do |department|
      parent_id = department.parent_department_id
      while parent_id.present? && !found.key?(parent_id)
        parent = by_id[parent_id]
        break if parent.blank?

        found[parent.id] = parent
        parent_id = parent.parent_department_id
      end
    end
    found.values
  end

  def sort_field_and_direction
    @sort_field_and_direction ||= begin
      field = SORT_FIELDS.include?(params[:sort].to_s) ? params[:sort].to_s : DEFAULT_SORT_FIELD
      direction = params[:direction].to_s
      direction = default_direction_for(field) unless %w[asc desc].include?(direction)
      [field, direction]
    end
  end

  def default_direction_for(field)
    field.to_s == "created_at" ? "desc" : "asc"
  end

  def sort_siblings(departments)
    sorted = departments.sort_by do |department|
      case current_sort_field
      when "created_at"
        department.created_at || Time.at(0)
      else
        department.name.to_s.downcase
      end
    end
    current_direction == "desc" ? sorted.reverse : sorted
  end

  def root_in_visible_set?(department, visible)
    department.parent_department_id.blank? || !visible.key?(department.parent_department_id)
  end

  def build_node(department, visible)
    children = sort_siblings(visible.values.select { |child| child.parent_department_id == department.id })
    child_nodes = children.map { |child| build_node(child, visible) }
    {
      department: department,
      children: child_nodes,
      departments_count: child_nodes.sum { |child| 1 + child[:departments_count].to_i },
      direct_count: child_nodes.size,
      depth: department.ancestry_depth
    }
  end
end
