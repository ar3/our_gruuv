# frozen_string_literal: true

module MilestonesHelper
  MILESTONE_INDEX_SORT_OPTIONS = [
    ["Attained date", "attained_at"],
    ["Person name", "person_name"],
    ["Ability name", "ability_name"],
    ["Milestone level", "milestone_level"]
  ].freeze

  MILESTONE_INDEX_VIEW_OPTIONS = (
    [["Wall (Recipient's style)", MilestonesQuery::RECIPIENT_WALL_VIEW]] +
    MilestoneCertificates::Context::STYLES.map { |style| ["Wall (#{style.label})", "wall_#{style.key}"] } +
    [["Table", "table"], ["List", "list"]]
  ).freeze

  MILESTONE_INDEX_SPOTLIGHT_OPTIONS = [
    ["Milestone Overview", "overview"],
    ["This quarter's Level Ups", "quarter_level_ups"],
    ["Level 4 & 5 Hall of Fame", "hall_of_fame"],
    ["Abilities in motion", "abilities_in_motion"],
    ["Top awarders & co-signers", "top_awarders"],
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
    MILESTONE_INDEX_VIEW_OPTIONS.find { |_label, value| value == view.to_s }&.first || MILESTONE_INDEX_VIEW_OPTIONS.first.first
  end

  def milestone_view_icon(view)
    case view.to_s
    when MilestonesQuery::RECIPIENT_WALL_VIEW then "bi-person-heart"
    when "table" then "bi-table"
    when "list" then "bi-list"
    else MilestoneCertificates::Context.style_for(view.to_s.delete_prefix("wall_"))&.icon || "bi-award"
    end
  end

  # One line of what the milestone level means, for the wall's mini certificates.
  def milestone_meaning_snippet(milestone, length: 110)
    description = milestone.ability.milestone_description(milestone.milestone_level)
    return nil if description.blank?

    truncate(strip_tags(render_markdown(description)).squish, length: length)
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
