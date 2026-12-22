# frozen_string_literal: true

# Neighborhood series helper for Insights (Directory + org-wide insight reports).
# Header switcher matches Inboxes / Huddles / Kudos Points Center.
module InsightsSeriesHeaderHelper
  SERIES_LABEL = "Insights"

  def insights_series_page?
    controller_path.to_s == "organizations/insights"
  end

  def insights_nav_active?
    insights_series_page?
  end

  def insights_series_current_key
    insights_series_current_key_for_controller || :directory
  end

  def insights_series_members(organization)
    members = [
      { key: :directory, label: "Directory", path: organization_insights_path(organization), icon: "bi-bar-chart-line" }
    ]
    insights_directory_groups(organization).each do |group|
      group[:items].each do |item|
        members << item.slice(:key, :label, :path, :icon)
      end
    end
    members
  end

  def insights_series_current_label(organization = current_organization)
    key = insights_series_current_key
    insights_series_members(organization).find { |member| member[:key] == key }&.fetch(:label) || SERIES_LABEL
  end

  def insights_series_menu_items(organization, current_key: insights_series_current_key)
    insights_series_members(organization).map do |member|
      member.merge(current: member[:key] == current_key)
    end
  end

  # Grouped by object; each page appears once under its primary group.
  def insights_directory_groups(organization)
    company = organization.root_company || organization
    groups = [
      {
        group: "Overall",
        icon: "bi-compass",
        items: [
          ({ key: :og_scorecard, label: "OG Scorecard", path: organization_insights_og_scorecard_path(organization), icon: "bi-table", blurb: "Organization-wide observation scorecard metrics." } if policy(company).view_observations?),
          ({ key: :real_og_leaders, label: "Real OG Leaders", path: organization_insights_real_og_leaders_path(organization), icon: "bi-stars", blurb: "Leaderboard of observation leaders across the organization." } if policy(company).view_observations?),
          ({ key: :og_consultations, label: "OG Consultations", path: organization_insights_og_consultations_path(organization), icon: "bi-robot", blurb: "Consult OG usage, kinds, and health-nudge send mix." } if policy(company).show?)
        ].compact
      },
      {
        group: "People & Teams",
        icon: "bi-people",
        items: [
          ({ key: :who_is_doing_what, label: "Who is doing what", path: organization_insights_who_is_doing_what_path(organization), icon: "bi-pie-chart", blurb: "How observation activity is distributed across the company." } if policy(company).view_observations?),
          ({ key: :teams, label: "Teams", path: organization_insights_teams_path(organization), icon: "bi-people", blurb: "Team counts and week-over-week team-owned goal activity." } if policy(company).view_goals?),
          ({ key: :departments, label: "Departments", path: organization_insights_departments_path(organization), icon: "bi-diagram-3", blurb: "Average assignments, abilities, and seats per department." } if policy(company).view_titles?)
        ].compact
      },
      {
        group: "Check-ins",
        icon: "bi-clipboard-check",
        items: [
          ({ key: :check_ins_progress, label: "Check-ins Progress", path: organization_insights_check_ins_progress_path(organization), icon: "bi-bar-chart-steps", blurb: "Clarity check-in progress across the organization over time." } if policy(organization).check_ins_health?),
          ({ key: :acknowledgements, label: "Acknowledgements", path: organization_insights_acknowledgements_path(organization), icon: "bi-hand-thumbs-up", blurb: "Acknowledged and unacknowledged finalized check-in ratings." } if policy(company).show?)
        ].compact
      },
      {
        group: "Observations & Feedback",
        icon: "bi-eye",
        items: [
          ({ key: :observations, label: "Observations", path: organization_insights_observations_path(organization), icon: "bi-eye", blurb: "Observation trends and analytics." } if policy(company).view_observations?),
          ({ key: :feedback_requests, label: "Feedback Requests", path: organization_insights_feedback_requests_path(organization), icon: "bi-chat-square-text", blurb: "Feedback request volume and completion." } if policy(company).view_feedback_requests?)
        ].compact
      },
      {
        group: "Goals & Prompts",
        icon: "bi-bullseye",
        items: [
          ({ key: :goals, label: "Goals", path: organization_insights_goals_path(organization), icon: "bi-bullseye", blurb: "Goal trends and confidence patterns." } if policy(company).view_goals?),
          ({ key: :prompts, label: "Prompts", path: organization_insights_prompts_path(organization), icon: "bi-journal-text", blurb: "Prompt usage and growth-plan activity." } if policy(company).view_prompts?)
        ].compact
      },
      {
        group: "MAAP",
        icon: "bi-diagram-3",
        items: [
          ({ key: :seats_titles_positions, label: "Titles & Positions", path: organization_insights_seats_titles_positions_path(organization), icon: "bi-briefcase", blurb: "Title and position coverage across the organization." } if policy(company).view_seats?),
          ({ key: :seats, label: "Seats", path: organization_insights_seats_path(organization), icon: "bi-person-workspace", blurb: "Seat lifecycle and considered, open, and filled coverage." } if policy(company).view_seats?),
          ({ key: :assignments, label: "Assignments", path: organization_insights_assignments_path(organization), icon: "bi-list-check", blurb: "Assignment coverage and utilization." } if policy(company).view_assignments?),
          ({ key: :abilities, label: "Abilities", path: organization_insights_abilities_path(organization), icon: "bi-award", blurb: "Ability catalog coverage, milestones, and ratings." } if policy(company).view_abilities?),
          ({ key: :milestones, label: "Milestones", path: organization_insights_milestones_path(organization), icon: "bi-trophy", blurb: "Milestones earned, momentum, notifications, and certificates." } if policy(company).view_abilities?),
          ({ key: :values, label: "Values", path: organization_insights_values_path(organization), icon: "bi-heart", blurb: "Aspirational values in OGOs, champions, and check-in clarity." } if policy(company).view_aspirations?)
        ].compact
      },
      {
        group: "Huddles & Library",
        icon: "bi-collection",
        items: [
          ({ key: :huddles, label: "Huddles", path: huddles_review_organization_path(organization), icon: "bi-chat-dots", blurb: "Huddle participation insights." } if policy(organization).show?),
          ({ key: :clarity_library, label: "Clarity Library", path: organization_insights_clarity_library_path(organization), icon: "bi-book", blurb: "Clarity Library coverage and document health." } if policy(company).clarity_library_health?)
        ].compact
      }
    ]

    groups.reject { |g| g[:items].empty? }
  end

  private

  def insights_series_current_key_for_controller
    return nil unless controller_path.to_s == "organizations/insights"

    case action_name.to_s
    when "index" then :directory
    when "og_scorecard" then :og_scorecard
    when "real_og_leaders" then :real_og_leaders
    when "og_consultations" then :og_consultations
    when "who_is_doing_what" then :who_is_doing_what
    when "teams" then :teams
    when "departments" then :departments
    when "check_ins_progress" then :check_ins_progress
    when "acknowledgements" then :acknowledgements
    when "observations" then :observations
    when "feedback_requests" then :feedback_requests
    when "goals" then :goals
    when "prompts" then :prompts
    when "seats_titles_positions" then :seats_titles_positions
    when "seats" then :seats
    when "assignments" then :assignments
    when "abilities" then :abilities
    when "milestones" then :milestones
    when "values" then :values
    when "clarity_library" then :clarity_library
    end
  end
end
