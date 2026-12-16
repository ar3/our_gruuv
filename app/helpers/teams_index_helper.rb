# frozen_string_literal: true

module TeamsIndexHelper
  VIEW_STYLE_LABELS = {
    "quick_view" => "Quick View",
    "goals_grouped" => "Goals-focused with team listed",
    "goals_titles_grouped" => "Goals-focused with titles",
    "goals_lifecycle_grouped" => "Goals past, present, and future",
    "huddle_grouped" => "Huddle-focused with team listed",
    "outcomes_grouped" => "Outcomes-focused with team listed",
    "outcomes_detail_grouped" => "Outcomes-focused with assignments",
    "assignments_grouped" => "Assignments-focused with team listed",
    "clarity_grouped" => "Library-focused with team listed",
    "maap_grouped" => "MAAP-focused with team listed",
    "asana_grouped" => "Asana-focused with team listed",
    "kudos_grouped" => "Kudos-focused with team listed"
  }.freeze

  VIEW_STYLE_GROUPS = [
    ["Preferred", [
      ["Quick View", "quick_view"],
      ["Goals-focused with team listed", "goals_grouped"],
      ["Outcomes-focused with team listed", "outcomes_grouped"]
    ]],
    ["More views", [
      ["Goals-focused with titles", "goals_titles_grouped"],
      ["Goals past, present, and future", "goals_lifecycle_grouped"],
      ["Huddle-focused with team listed", "huddle_grouped"],
      ["Outcomes-focused with assignments", "outcomes_detail_grouped"],
      ["Assignments-focused with team listed", "assignments_grouped"],
      ["Library-focused with team listed", "clarity_grouped"],
      ["MAAP-focused with team listed", "maap_grouped"],
      ["Asana-focused with team listed", "asana_grouped"],
      ["Kudos-focused with team listed", "kudos_grouped"]
    ]]
  ].freeze

  STYLE_COLUMN_LABELS = {
    "goals" => "Started Team Goals",
    "goals_titles" => "Started Team Goals",
    "goals_lifecycle" => "Past, present, and future",
    "huddle" => "Huddle",
    "outcomes" => "Primary outcomes",
    "outcomes_detail" => "Outcomes and assignments",
    "assignments" => "Assignment needs",
    "clarity" => "Clarity Library",
    "maap" => "Maintained MAAP",
    "asana" => "Asana",
    "kudos" => "Recent kudos"
  }.freeze

  SORT_OPTIONS = [["Team name", "name"]].freeze
  DIRECTION_OPTIONS = [["Ascending", "asc"], ["Descending", "desc"]].freeze
  SPOTLIGHT_OPTIONS = [["Team goal confidence", "confidence_overview"], ["None", "none"]].freeze

  def teams_index_view_style_label(view)
    VIEW_STYLE_LABELS[view.to_s] || view.to_s.humanize
  end

  def teams_index_sort_label(sort)
    SORT_OPTIONS.find { |_label, value| value == sort.to_s }&.first || "Team name"
  end

  def teams_index_direction_label(direction)
    DIRECTION_OPTIONS.find { |_label, value| value == direction.to_s }&.first || "Ascending"
  end

  def teams_index_direction_outcome_label(direction)
    direction.to_s == "desc" ? "Z to A" : "A to Z"
  end

  def teams_index_direction_toggle_label(direction = @direction)
    next_direction = direction.to_s == "asc" ? "desc" : "asc"
    "Sort #{teams_index_direction_outcome_label(next_direction)}"
  end

  def teams_index_direction_toggle_path(organization, direction = @direction)
    next_direction = direction.to_s == "asc" ? "desc" : "asc"
    teams_index_path_with(organization, direction: next_direction)
  end

  def teams_index_spotlight_label(spotlight)
    SPOTLIGHT_OPTIONS.find { |_label, value| value == spotlight.to_s }&.first || "Team goal confidence"
  end

  def teams_index_path_with(organization, overrides = {})
    query = request.query_parameters.merge(overrides.stringify_keys)
    query.reject! { |_key, value| value.blank? }
    organization_teams_path(organization, query)
  end

  def teams_index_quick_view?(view = @view_style)
    view.to_s == "quick_view"
  end

  def teams_index_grouped_view?(view = @view_style)
    !teams_index_quick_view?(view)
  end

  def teams_quick_view_index_path(organization, team, overrides = {})
    teams_index_path_with(
      organization,
      { view: "quick_view", team: team.id }.merge(overrides)
    )
  end

  def teams_quick_view_department_open?(node, selected_team)
    return false if selected_team.blank?

    Array(node.items).any? { |team| team.id == selected_team.id } ||
      Array(node.children).any? { |child| teams_quick_view_department_open?(child, selected_team) }
  end

  def teams_quick_view_department_direct_count(node)
    Array(node.items).size
  end

  def teams_quick_view_department_total_count(node)
    teams_quick_view_department_direct_count(node) +
      Array(node.children).sum { |child| teams_quick_view_department_total_count(child) }
  end

  def teams_index_style_family(view = @view_style)
    view.to_s.sub(/_grouped\z/, "")
  end

  def teams_index_style_column_label(view = @view_style)
    STYLE_COLUMN_LABELS[teams_index_style_family(view)] || "Details"
  end

  def teams_index_confidence_status_class(status)
    case status.to_s
    when EngagementHealth::HEALTHY then "bg-success"
    when EngagementHealth::WARNING then "bg-warning"
    else "bg-danger"
    end
  end

  def teams_index_confidence_text_class(status)
    case status.to_s
    when EngagementHealth::HEALTHY then "text-success"
    when EngagementHealth::WARNING then "text-warning"
    else "text-danger"
    end
  end

  def teams_index_team_type_filter
    @team_type_filter || Teams::TeamTypeFilter.from_params(params)
  end

  def teams_index_show_type_badge?(_team = nil)
    teams_index_team_type_filter.mixed?
  end

  def teams_index_team_type_path(organization, preset)
    value = preset.to_s == Teams::TeamTypeFilter::DEFAULT_KEY ? nil : preset
    teams_index_path_with(organization, team_types: value)
  end

  def teams_index_lifecycle_view?(view = @view_style)
    teams_index_style_family(view) == "goals_lifecycle"
  end
end
