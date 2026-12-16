# frozen_string_literal: true

module TeamsHealthHelper
  GOAL_CONFIDENCE_HEALTHY_DAYS = EngagementHealth::Thresholds::GOAL_CONFIDENCE_HEALTHY_WITHIN_DAYS
  GOAL_CONFIDENCE_NEEDS_ATTENTION_DAYS = EngagementHealth::Thresholds::GOAL_CONFIDENCE_NEEDS_ATTENTION_AT_DAYS
  COMPLETED_GOAL_WINDOW_DAYS = EngagementHealth::Thresholds::COMPLETED_GOAL_WINDOW_DAYS

  def teams_health_definition_lines
    [
      "Overall team health is the worse of Team Goal Confidence and Team-owned document health.",
      "Team Goal Confidence uses the same Gruuv Health rules as teammate Goal Confidence. Only Team-owned goals are scored. Best status wins. No scored Team-owned goals is Needs Attention.",
      "Scored goals: active goals plus goals completed in the last #{COMPLETED_GOAL_WINDOW_DAYS} days (drafts are not scored). Healthy — checked within #{GOAL_CONFIDENCE_HEALTHY_DAYS} days. Warning — #{GOAL_CONFIDENCE_HEALTHY_DAYS + 1}–#{GOAL_CONFIDENCE_NEEDS_ATTENTION_DAYS - 1} days. Needs Attention — ≥ #{GOAL_CONFIDENCE_NEEDS_ATTENTION_DAYS} days, never, or no scored Team-owned goals.",
      "Owned-document health uses Clarity Library freshness on unarchived docs the team owns. Linked docs are out. Worst document wins. A team with no owned docs is Healthy until it owns one."
    ]
  end

  def teams_health_status_label(status)
    EngagementHealth::STATUS_LABELS[status.to_s] || status.to_s.humanize
  end

  def teams_health_status_badge_class(status)
    case status.to_s
    when EngagementHealth::HEALTHY then "text-bg-success"
    when EngagementHealth::WARNING then "text-bg-warning"
    else "text-bg-danger"
    end
  end

  def teams_health_status_text_class(status)
    case status.to_s
    when EngagementHealth::HEALTHY then "text-success"
    when EngagementHealth::WARNING then "text-warning"
    else "text-danger"
    end
  end

  def teams_health_path_with(organization, team_types:)
    query = {}
    key = team_types.to_s
    query[:team_types] = key unless key.blank? || key == Teams::TeamTypeFilter::DEFAULT_KEY || Teams::TeamTypeFilter::LEGACY_DEFAULT_KEYS.include?(key)
    organization_teams_health_path(organization, query)
  end

  def teams_health_show_type_badge?
    (@team_type_filter || @overview&.team_type_filter)&.mixed?
  end
end
