module DepartmentsHelper
  DEPARTMENT_INDEX_SORT_OPTIONS = [
    ["Name", "name"],
    ["Created date", "created_at"]
  ].freeze

  DEPARTMENT_INDEX_VIEW_OPTIONS = [
    ["Quick View", "quick_view"],
    ["Tree", "tree"]
  ].freeze

  DEPARTMENT_INDEX_SPOTLIGHT_OPTIONS = [
    ["Recently Created", "recently_created"],
    ["None", "none"]
  ].freeze

  def departments_index_path_with(organization, overrides = {})
    query = request.query_parameters.stringify_keys.merge(overrides.stringify_keys)
    query = query.except("controller", "action", "id", "organization_id")
    query = query.compact_blank
    organization_departments_path(organization, query)
  end

  def department_index_sort_label(field = @current_sort)
    DEPARTMENT_INDEX_SORT_OPTIONS.find { |_label, value| value == field.to_s }&.first || "Name"
  end

  def department_index_view_label(view = @current_view)
    DEPARTMENT_INDEX_VIEW_OPTIONS.find { |_label, value| value == view.to_s }&.first || "Quick View"
  end

  def department_index_spotlight_label(spotlight = @current_spotlight)
    DEPARTMENT_INDEX_SPOTLIGHT_OPTIONS.find { |_label, value| value == spotlight.to_s }&.first || "None"
  end

  def department_index_quick_view?(view = @current_view)
    view.to_s == "quick_view"
  end

  def departments_quick_view_index_path(organization, department, overrides = {})
    departments_index_path_with(
      organization,
      { view: "quick_view", department: department.id }.merge(overrides)
    )
  end

  def departments_quick_view_open?(node, selected_department)
    return false if selected_department.blank?

    department = node[:department]
    return true if department.id == selected_department.id

    Array(node[:children]).any? { |child| departments_quick_view_open?(child, selected_department) }
  end

  def departments_quick_view_direct_count(node)
    node[:direct_count].to_i
  end

  def departments_quick_view_total_count(node)
    node[:departments_count].to_i
  end

  def department_index_direction_outcome_label(field, direction)
    descending = direction.to_s == "desc"
    case field.to_s
    when "name"
      descending ? "Z to A" : "A to Z"
    when "created_at"
      descending ? "Newest first" : "Oldest first"
    else
      descending ? "Descending" : "Ascending"
    end
  end

  def department_index_direction_toggle_label(field = @current_sort, direction = @current_direction)
    next_direction = direction.to_s == "asc" ? "desc" : "asc"
    "Sort #{department_index_direction_outcome_label(field, next_direction)}"
  end

  def department_index_direction_toggle_path(organization, field = @current_sort, direction = @current_direction)
    next_direction = direction.to_s == "asc" ? "desc" : "asc"
    departments_index_path_with(organization, sort: field, direction: next_direction)
  end

  def departments_archived_quick_filter_path(organization, show_archived)
    departments_index_path_with(organization, show_archived: show_archived ? "1" : nil)
  end
end
