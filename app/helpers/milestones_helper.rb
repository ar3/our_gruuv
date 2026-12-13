# frozen_string_literal: true

module MilestonesHelper
  MILESTONE_INDEX_SORT_OPTIONS = [
    ["Attained date", "attained_at"],
    ["Person name", "person_name"],
    ["Ability name", "ability_name"],
    ["Milestone level", "milestone_level"]
  ].freeze

  MILESTONE_INDEX_VIEW_OPTIONS = [
    ["Table", "table"],
    ["List", "list"],
    ["Wall (Trophy)", "wall_trophy"],
    ["Wall (Badge)", "wall_badge"],
    ["Wall (Confetti)", "wall_confetti"]
  ].freeze

  MILESTONE_INDEX_SPOTLIGHT_OPTIONS = [
    ["Milestone Overview", "overview"],
    ["High Achievers", "high_achievers"],
    ["Level 5 Achievements", "level_5"],
    ["Recent Milestones", "recent"],
    ["None", "none"]
  ].freeze

  MILESTONE_FOOTER_TIMEFRAME_OPTIONS = [
    ["Last 30 days", "last_30_days"],
    ["Last 90 days", "last_90_days"],
    ["This year", "this_year"],
    ["All time", "all"]
  ].freeze

  def celebrate_milestones_path_with(organization, overrides = {})
    query = request.query_parameters.stringify_keys.merge(overrides.stringify_keys)
    query = query.except("controller", "action", "id", "organization_id")
    query = query.compact_blank
    celebrate_milestones_organization_path(organization, query)
  end

  def milestone_index_sort_label(field = @current_sort)
    MILESTONE_INDEX_SORT_OPTIONS.find { |_label, value| value == field.to_s }&.first || "Attained date"
  end

  def milestone_index_view_label(view = @current_view)
    MILESTONE_INDEX_VIEW_OPTIONS.find { |_label, value| value == view.to_s }&.first || "Wall (Badge)"
  end

  def milestone_index_spotlight_label(spotlight = @current_spotlight)
    MILESTONE_INDEX_SPOTLIGHT_OPTIONS.find { |_label, value| value == spotlight.to_s }&.first || "Milestone Overview"
  end

  def milestone_index_direction_outcome_label(field, direction)
    descending = direction.to_s == "desc"
    case field.to_s
    when "person_name", "ability_name"
      descending ? "Z to A" : "A to Z"
    when "attained_at"
      descending ? "Newest first" : "Oldest first"
    when "milestone_level"
      descending ? "Highest first" : "Lowest first"
    else
      descending ? "Descending" : "Ascending"
    end
  end

  def milestone_index_direction_toggle_label(field = @current_sort, direction = @current_direction)
    next_direction = direction.to_s == "asc" ? "desc" : "asc"
    "Sort #{milestone_index_direction_outcome_label(field, next_direction)}"
  end

  def milestone_index_direction_toggle_path(organization, field = @current_sort, direction = @current_direction)
    next_direction = direction.to_s == "asc" ? "desc" : "asc"
    celebrate_milestones_path_with(organization, sort: field, direction: next_direction)
  end
end
