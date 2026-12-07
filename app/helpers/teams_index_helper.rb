# frozen_string_literal: true

module TeamsIndexHelper
  VIEW_STYLE_LABELS = {
    "goals_grouped" => "Goals-focused with team listed · Grouped",
    "goals_flat" => "Goals-focused with team listed · Flat",
    "goals_titles_grouped" => "Goals-focused with titles · Grouped",
    "huddle_grouped" => "Huddle-focused with team listed · Grouped",
    "huddle_flat" => "Huddle-focused with team listed · Flat",
    "people_grouped" => "People-focused with team listed · Grouped",
    "people_flat" => "People-focused with team listed · Flat",
    "people_roster_flat" => "People-focused with names · Flat",
    "outcomes_grouped" => "Outcomes-focused with team listed · Grouped",
    "outcomes_flat" => "Outcomes-focused with team listed · Flat",
    "outcomes_detail_flat" => "Outcomes-focused with assignments · Flat",
    "assignments_grouped" => "Assignments-focused with team listed · Grouped",
    "clarity_flat" => "Library-focused with team listed · Flat",
    "maap_grouped" => "MAAP-focused with team listed · Grouped",
    "asana_flat" => "Asana-focused with team listed · Flat",
    "kudos_grouped" => "Kudos-focused with team listed · Grouped"
  }.freeze

  VIEW_STYLE_GROUPS = [
    ["Preferred", [
      ["Goals-focused with team listed · Grouped", "goals_grouped"],
      ["Goals-focused with team listed · Flat", "goals_flat"],
      ["Outcomes-focused with team listed · Grouped", "outcomes_grouped"],
      ["Outcomes-focused with team listed · Flat", "outcomes_flat"],
      ["People-focused with team listed · Grouped", "people_grouped"],
      ["People-focused with team listed · Flat", "people_flat"]
    ]],
    ["More views", [
      ["Goals-focused with titles · Grouped", "goals_titles_grouped"],
      ["Huddle-focused with team listed · Grouped", "huddle_grouped"],
      ["Huddle-focused with team listed · Flat", "huddle_flat"],
      ["People-focused with names · Flat", "people_roster_flat"],
      ["Outcomes-focused with assignments · Flat", "outcomes_detail_flat"],
      ["Assignments-focused with team listed · Grouped", "assignments_grouped"],
      ["Library-focused with team listed · Flat", "clarity_flat"],
      ["MAAP-focused with team listed · Grouped", "maap_grouped"],
      ["Asana-focused with team listed · Flat", "asana_flat"],
      ["Kudos-focused with team listed · Grouped", "kudos_grouped"]
    ]]
  ].freeze

  STYLE_COLUMN_LABELS = {
    "goals" => "Goal Confidence",
    "goals_titles" => "Team goals",
    "huddle" => "Huddle",
    "people" => "Members",
    "people_roster" => "Roster",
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

  def teams_index_spotlight_label(spotlight)
    SPOTLIGHT_OPTIONS.find { |_label, value| value == spotlight.to_s }&.first || "Team goal confidence"
  end

  def teams_index_path_with(organization, overrides = {})
    query = request.query_parameters.merge(overrides.stringify_keys)
    query.reject! { |_key, value| value.blank? }
    organization_teams_path(organization, query)
  end

  def teams_index_grouped_view?(view = @view_style)
    view.to_s.end_with?("_grouped")
  end

  def teams_index_style_family(view = @view_style)
    view.to_s.sub(/_(grouped|flat)\z/, "")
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

  def teams_index_show_type_badge?(team)
    team.team_type.to_s != "general" || params[:team_types].to_s == "all"
  end
end
