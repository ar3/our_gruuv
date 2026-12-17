module NavigationHelper
  # Get the root company for the current organization
  def current_company
    @current_company ||= current_organization&.root_company || current_organization
  end

  # Teammates page filtered to the given manager's reports with Employee Health Overview.
  def my_employees_directory_path(organization = current_organization, manager_teammate: current_company_teammate)
    organization_employees_path(
      organization,
      **MyEmployeesLink.path_params(manager_teammate_id: manager_teammate&.id)
    )
  end
  
  # Calculate pending items count for Get Shit Done dashboard.
  # Request-memoized; 5m Rails cache on the service side, refreshed on GSD/SI visits.
  def pending_get_shit_done_count(teammate)
    return 0 unless teammate

    @pending_gsd_count ||= GetShitDoneQueryService.header_pending_count(teammate)
  end

  # Count of Something Interesting items since last SI visit (same baseline as the SI tab).
  # Request-memoized; 1h Rails cache on the service side, written 0 when SI is visited
  # and refreshed with the live count when GSD is visited.
  def something_interesting_pending_count(teammate)
    return 0 unless teammate

    @something_interesting_pending_count ||= SomethingInterestingQueryService.header_pending_count(teammate)
  end

  # Navigation structure definition
  def navigation_structure
    return [] unless current_organization && current_person

    casual = current_company_teammate&.person&.casual_name.presence || "My"
    dashboard_label = casual == "My" ? "My Dashboard" : "#{casual}'s Dashboard"

    [
      {
        label: 'OG Academy',
        icon: 'bi-mortarboard',
        path: organization_og_academy_path(current_organization),
        section: nil,
        policy_check: -> { policy(current_organization).show? }
      },
      {
        label: dashboard_label,
        icon: 'bi-house-door',
        path: organization_start_here_path(current_organization),
        section: nil,
        policy_check: -> { policy(current_organization).show? }
      },
      {
        label: 'Inboxes',
        icon: 'bi-inboxes',
        path: organization_inboxes_path(current_organization),
        section: nil,
        policy_check: -> { current_company_teammate.present? && policy(current_organization).inboxes? },
        active_check: -> { inbox_series_page? }
      },
      {
        label: 'Check-ins',
        icon: 'bi-clipboard-check',
        path: organization_check_ins_path(current_organization),
        section: nil,
        policy_check: -> { current_company_teammate.present? && policy(current_company_teammate).view_check_ins? },
        active_check: -> { controller_path == 'organizations/check_ins' }
      },
      {
        label: 'About Me',
        icon: 'bi-person',
        section: 'about_me',
        items: [
          {
            label: "About #{current_company_teammate&.person&.casual_name || 'Me'}",
            icon: 'bi-person',
            path: about_me_organization_company_teammate_path(current_organization, current_company_teammate),
            policy_check: -> { current_company_teammate && policy(current_company_teammate).view_check_ins? },
            coming_soon: false
          },
          {
            label: one_on_one_hub_label,
            icon: 'bi-link-45deg',
            path: organization_company_teammate_one_on_one_link_path(current_organization, current_company_teammate),
            policy_check: -> {
              current_company_teammate.present? &&
                policy(OneOnOneLink.new(teammate: current_company_teammate)).show?
            },
            active_check: -> { controller_name == 'one_on_one_links' && action_name == 'show' },
            coming_soon: false
          },
          {
            label: 'My Check-In',
            icon: 'bi-clipboard-check',
            path: organization_company_teammate_check_ins_path(current_organization, current_company_teammate),
            policy_check: -> { policy(current_company_teammate).view_check_ins? },
            active_check: -> { nav_my_check_in_item_active? },
            coming_soon: false
          },
          {
            label: "OGO's involving me",
            icon: 'bi-person',
            path: organization_observations_path(current_organization, involving_teammate_id: current_company_teammate&.id),
            policy_check: -> { current_company_teammate.present? && policy(current_company).view_observations? },
            coming_soon: false
          },
          {
            label: 'My Feedback Requests',
            icon: 'bi-chat-dots',
            path: current_company_teammate ? ogos_feedback_requests_organization_company_teammate_path(current_organization, "me") : organization_feedback_requests_path(current_organization),
            policy_check: -> { policy(current_company).view_feedback_requests? },
            active_check: -> {
              next false unless controller_path == "organizations/company_teammates/ogos" && action_name == "feedback_requests"
              next false if current_company_teammate.blank?

              id = params[:id].to_s
              id.in?(%w[me my]) || id == current_company_teammate.id.to_s
            },
            coming_soon: false
          },
          {
            label: "My #{company_label_plural('prompt', 'Prompts')}",
            icon: 'bi-journal-text',
            path: organization_prompts_path(current_organization),
            policy_check: -> { policy(current_company).view_prompts? },
            active_check: -> { nav_prompts_item_active? },
            coming_soon: false
          },
          {
            label: 'My Goals',
            icon: 'bi-bullseye',
            path: current_company_teammate ? organization_goals_path(current_organization, owner_id: "CompanyTeammate_#{current_company_teammate.id}") : organization_goals_path(current_organization),
            policy_check: -> { policy(current_company).view_goals? },
            active_check: -> { nav_goals_item_active? },
            coming_soon: false
          },
          {
            label: 'Something Interesting',
            icon: 'bi-stars',
            path: something_interesting_organization_get_shit_done_path(current_organization),
            policy_check: -> { current_company_teammate.present? && policy(current_company_teammate).view_check_ins? },
            active_check: -> { controller_path == 'organizations/get_shit_done' && action_name == 'something_interesting' },
            coming_soon: false
          },
          {
            label: 'Notifications',
            icon: 'bi-bell',
            path: current_company_teammate ? organization_company_teammate_notifications_path(current_organization, current_company_teammate) : '#',
            policy_check: -> { current_company_teammate.present? },
            active_check: -> { controller_path == 'organizations/company_teammates/notifications' },
            coming_soon: false
          },
          {
            label: 'My Growth',
            icon: 'bi-flask',
            path: my_growth_experiences_organization_company_teammate_path(current_organization, current_company_teammate),
            policy_check: -> { current_company_teammate.present? && policy(current_company_teammate).view_check_ins? },
            active_check: -> { controller_path == 'organizations/company_teammates' && action_name.start_with?('my_growth') },
            coming_soon: false
          },
          {
            label: 'My Huddles',
            icon: 'bi-person',
            path: my_huddles_path,
            policy_check: -> { policy(Huddle).show? },
            coming_soon: false
          }
        ]
      },
      {
        label: 'Observations (OGO)',
        icon: 'bi-eye',
        section: 'observations_ogo',
        items: [
          {
            label: 'Add New OGO',
            icon: 'bi-plus-circle',
            path: select_type_organization_observations_path(current_organization),
            policy_check: -> { policy(current_company).view_observations? },
            coming_soon: false
          },
          {
            label: "#{current_organization&.name || 'Organization'} Kudos",
            icon: 'bi-gift',
            path: organization_observations_path(
              current_organization,
              privacy: %w[public_to_company public_to_world],
              spotlight: 'most_observed',
              view: 'wall'
            ),
            policy_check: -> { policy(current_company).view_observations? },
            coming_soon: false
          },
          {
            label: "OGO's involving me",
            icon: 'bi-person',
            path: organization_observations_path(current_organization, involving_teammate_id: current_company_teammate&.id),
            policy_check: -> { current_company_teammate.present? && policy(current_company).view_observations? },
            coming_soon: false
          },
          {
            label: 'All observations',
            icon: 'bi-list-ul',
            path: organization_observations_path(current_organization),
            policy_check: -> { policy(current_company).view_observations? },
            coming_soon: false
          },
          {
            label: 'Consult OG to Find OGOs',
            icon: 'bi-stars',
            path: organization_possible_observation_consults_path(current_organization),
            policy_check: -> { policy(::PossibleObservationConsult).index? },
            coming_soon: false
          }
        ]
      },
      {
        label: 'Goals',
        icon: 'bi-bullseye',
        section: 'goals',
        items: [
          {
            label: 'Add New Goals',
            icon: 'bi-plus-circle',
            path: select_create_organization_goals_path(current_organization),
            policy_check: -> { policy(current_company).view_goals? },
            active_check: -> { controller_path == 'organizations/goals' && action_name == 'select_create' },
            coming_soon: false
          },
          {
            label: 'Bulk Edit Goals',
            icon: 'bi-table',
            path: organization_goals_bulk_edit_path(current_organization),
            policy_check: -> { policy(current_company).view_goals? && current_company_teammate.present? },
            active_check: -> { controller_path == 'organizations/goals_bulk_edit' },
            coming_soon: false
          },
          {
            label: 'My personal goals',
            icon: 'bi-bullseye',
            path: current_company_teammate ? organization_goals_path(current_organization, owner_id: "CompanyTeammate_#{current_company_teammate.id}") : organization_goals_path(current_organization),
            policy_check: -> { policy(current_company).view_goals? },
            active_check: -> { nav_goals_item_active? },
            coming_soon: false
          },
          {
            label: 'My team goals',
            icon: 'bi-people',
            path: organization_goals_path(current_organization, owner_id: 'all_my_teams'),
            policy_check: -> { policy(current_company).view_goals? },
            active_check: -> { nav_my_team_goals_item_active? },
            coming_soon: false
          },
          {
            label: 'My department goals',
            icon: 'bi-building',
            path: organization_goals_path(current_organization, owner_id: 'my_department'),
            policy_check: -> { policy(current_company).view_goals? },
            active_check: -> { nav_my_department_goals_item_active? },
            coming_soon: false
          },
          {
            label: "My employees' goals",
            icon: 'bi-person-badge',
            path: organization_goals_path(current_organization, owner_id: 'my_employees'),
            policy_check: -> { policy(current_company).view_goals? },
            active_check: -> { nav_my_employees_goals_item_active? },
            coming_soon: false
          },
          {
            label: 'Goals Hierarchy Map',
            icon: 'bi-diagram-3',
            path: organization_goal_impact_scanner_path(current_organization),
            policy_check: -> { policy(current_company).view_goals? },
            active_check: -> { controller_path == 'organizations/goal_impact_scanner' },
            coming_soon: false
          }
        ]
      },
      {
        label: 'Teammate Directory',
        icon: 'bi-people',
        section: 'directory',
        items: [
          {
            label: 'View Teammates',
            icon: 'bi-people',
            path: organization_employees_path(current_organization, spotlight: 'teammate_tenures'),
            policy_check: -> { policy(Organization).show? },
            coming_soon: false
          },
          {
            label: 'My Employees',
            icon: 'bi-person-badge',
            path: my_employees_directory_path,
            policy_check: -> { current_company_teammate&.has_direct_reports? && policy(Organization).show? },
            coming_soon: false
          },
          {
            label: 'Employee Hierarchy',
            icon: 'bi-diagram-3',
            path: organization_employees_path(
              current_organization,
              spotlight: 'manager_distribution',
              status: %w[unassigned_employee assigned_employee],
              view: 'vertical_hierarchy'
            ),
            policy_check: -> { policy(Organization).show? },
            coming_soon: false
          },
          {
            label: 'Departments',
            icon: 'bi-building',
            path: organization_departments_path(current_organization),
            policy_check: -> { policy(current_organization).show? },
            coming_soon: false
          },
          {
            label: 'Teams',
            icon: 'bi-people',
            path: organization_teams_path(current_organization),
            policy_check: -> { policy(current_organization).show? },
            coming_soon: false
          }
        ]
      },
      {
        label: 'Celebrate Milestones',
        icon: 'bi-trophy',
        section: 'celebrate_milestones',
        items: [
          {
            label: 'Celebrate Milestones',
            icon: 'bi-trophy',
            path: celebrate_milestones_organization_path(current_organization),
            policy_check: -> { policy(current_organization).show? },
            coming_soon: false
          },
          {
            label: 'Award Milestone',
            icon: 'bi-trophy',
            path: new_organization_teammate_milestone_path(current_organization),
            policy_check: -> { policy(TeammateMilestone).create? },
            active_check: lambda {
              controller_path == 'organizations/teammate_milestones' &&
                %w[new create select_teammate select_ability].include?(action_name)
            },
            coming_soon: false
          },
          {
            label: 'Bulk award milestones',
            icon: 'bi-trophy',
            path: begin
              if current_company_teammate.present?
                new_bulk_milestone_award_organization_company_teammate_path(current_organization, current_company_teammate)
              else
                celebrate_milestones_organization_path(current_organization)
              end
            end,
            policy_check: lambda {
              current_company_teammate.present? &&
                policy(TeammateMilestone).create?
            },
            active_check: lambda {
              controller_path == 'organizations/company_teammates/bulk_milestone_awards'
            },
            coming_soon: false
          }
        ]
      },
      {
        label: 'Huddles',
        icon: 'bi-chat-dots',
        path: organization_huddles_path(current_organization),
        section: nil,
        policy_check: -> { current_organization.present? && policy(Huddle).show? },
        active_check: -> { huddle_series_page? }
      },
      {
        label: 'Insights',
        icon: 'bi-bar-chart-line',
        section: 'insights',
        items: [
          {
            label: 'OG Scorecard',
            icon: 'bi-table',
            path: organization_insights_og_scorecard_path(current_organization),
            policy_check: -> { policy(current_company).view_observations? },
            coming_soon: false
          },
          {
            label: 'Real OG Leaders',
            icon: 'bi-stars',
            path: organization_insights_real_og_leaders_path(current_organization),
            policy_check: -> { policy(current_company).view_observations? },
            coming_soon: false
          },
          {
            label: 'Who is doing what',
            icon: 'bi-pie-chart',
            path: organization_insights_who_is_doing_what_path(current_organization),
            policy_check: -> { policy(current_company).view_observations? },
            coming_soon: false
          },
          {
            label: 'Check-ins Health',
            icon: 'bi-heart-pulse',
            path: organization_check_ins_health_path(current_organization),
            policy_check: -> { policy(current_organization).check_ins_health? },
            coming_soon: false
          },
          {
            label: 'Expectations Compliance',
            icon: 'bi-clipboard-check',
            path: organization_expectations_compliance_path(current_organization),
            policy_check: -> { policy(current_organization).expectations_compliance? },
            coming_soon: false
          },
          {
            label: 'Goals Health',
            icon: 'bi-heart-pulse',
            path: organization_goals_health_path(current_organization),
            policy_check: -> { policy(current_organization).goals_health? },
            coming_soon: false
          },
          {
            label: 'Milestones Health',
            icon: 'bi-heart-pulse',
            path: organization_milestones_health_path(current_organization),
            policy_check: -> { policy(current_organization).milestones_health? },
            coming_soon: false
          },
          {
            label: 'Observations Health',
            icon: 'bi-heart-pulse',
            path: organization_observations_health_path(current_organization),
            policy_check: -> { policy(current_organization).observations_health? },
            coming_soon: false
          },
          {
            label: 'Assignments Health',
            icon: 'bi-heart-pulse',
            path: organization_assignments_health_path(current_organization),
            policy_check: -> { policy(current_organization).assignments_health? },
            coming_soon: false
          },
          {
            label: 'Values Health',
            icon: 'bi-heart-pulse',
            path: organization_values_health_path(current_organization),
            policy_check: -> { policy(current_organization).values_health? },
            coming_soon: false
          },
          {
            label: 'Abilities Health',
            icon: 'bi-heart-pulse',
            path: organization_abilities_health_path(current_organization),
            policy_check: -> { policy(current_organization).abilities_health? },
            coming_soon: false
          },
          {
            label: 'Position Health',
            icon: 'bi-heart-pulse',
            path: organization_positions_health_path(current_organization),
            policy_check: -> { policy(current_organization).positions_health? },
            coming_soon: false
          },
          {
            label: 'OG Health',
            icon: 'bi-shield-check',
            path: organization_og_health_path(current_organization),
            policy_check: -> { policy(current_organization).protect_flow? },
            active_check: -> { controller_path == 'organizations/protect_flow' },
            coming_soon: false
          },
          {
            label: 'Observations',
            icon: 'bi-eye',
            path: organization_insights_observations_path(current_organization),
            policy_check: -> { policy(current_company).view_observations? },
            coming_soon: false
          },
          {
            label: 'Feedback Requests',
            icon: 'bi-chat-square-text',
            path: organization_insights_feedback_requests_path(current_organization),
            policy_check: -> { policy(current_company).view_feedback_requests? },
            coming_soon: false
          },
          {
            label: 'OG Consultations',
            icon: 'bi-robot',
            path: organization_insights_og_consultations_path(current_organization),
            policy_check: -> { policy(current_company).show? },
            coming_soon: false
          },
          {
            label: 'Seats',
            icon: 'bi-person-workspace',
            path: organization_insights_seats_path(current_organization),
            policy_check: -> { policy(current_company).view_seats? },
            coming_soon: false
          },
          {
            label: 'Titles & Positions',
            icon: 'bi-briefcase',
            path: organization_insights_seats_titles_positions_path(current_organization),
            policy_check: -> { policy(current_company).view_seats? },
            coming_soon: false
          },
          {
            label: 'Assignments',
            icon: 'bi-list-check',
            path: organization_insights_assignments_path(current_organization),
            policy_check: -> { policy(current_company).view_assignments? },
            coming_soon: false
          },
          {
            label: 'Abilities',
            icon: 'bi-award',
            path: organization_insights_abilities_path(current_organization),
            policy_check: -> { policy(current_company).view_abilities? },
            coming_soon: false
          },
          {
            label: 'Milestones',
            icon: 'bi-trophy',
            path: organization_insights_milestones_path(current_organization),
            policy_check: -> { policy(current_company).view_abilities? },
            coming_soon: false
          },
          {
            label: 'Values',
            icon: 'bi-heart',
            path: organization_insights_values_path(current_organization),
            policy_check: -> { policy(current_company).view_aspirations? },
            coming_soon: false
          },
          {
            label: 'Goals',
            icon: 'bi-bullseye',
            path: organization_insights_goals_path(current_organization),
            policy_check: -> { policy(current_company).view_goals? },
            coming_soon: false
          },
          {
            label: 'Prompts',
            icon: 'bi-journal-text',
            path: organization_insights_prompts_path(current_organization),
            policy_check: -> { policy(current_company).view_prompts? },
            coming_soon: false
          },
          {
            label: 'Huddles',
            icon: 'bi-chat-dots',
            path: huddles_review_organization_path(current_organization),
            policy_check: -> { policy(current_organization).show? },
            coming_soon: false
          },
          {
            label: 'Acknowledgement nudges',
            icon: 'bi-bell',
            path: organization_check_ins_acknowledgement_nudges_path(current_organization),
            policy_check: -> { policy(current_organization).check_ins_health? },
            coming_soon: false
          },
          {
            label: 'Acknowledgements',
            icon: 'bi-hand-thumbs-up',
            path: organization_insights_acknowledgements_path(current_organization),
            policy_check: -> { policy(current_company).show? },
            coming_soon: false
          },
          {
            label: 'Check-ins Progress',
            icon: 'bi-bar-chart-steps',
            path: organization_insights_check_ins_progress_path(current_organization),
            policy_check: -> { policy(current_organization).check_ins_health? },
            coming_soon: false
          }
        ]
      },
      {
        label: "#{company_label_plural('kudos_point', 'Kudos Point')} Center",
        icon: 'bi-coin',
        section: 'kudos_center',
        items: [
          {
            label: 'My Balance',
            icon: 'bi-wallet2',
            path: kudos_points_organization_company_teammate_path(current_organization, current_company_teammate),
            policy_check: -> { policy(:kudos).view_dashboard? },
            coming_soon: false
          },
          {
            label: 'Rewards Catalog',
            icon: 'bi-gift',
            path: organization_kudos_rewards_rewards_path(current_organization),
            policy_check: -> { policy(:kudos).view_dashboard? },
            coming_soon: false
          },
          {
            label: "#{company_label_plural('kudos_point', 'Kudos Point')} Leader Board",
            icon: 'bi-trophy',
            path: organization_kudos_rewards_leaderboard_path(current_organization),
            policy_check: -> { policy(:kudos).view_dashboard? },
            coming_soon: false
          },
          {
            label: "#{company_label_plural('kudos_point', 'Kudos Point')} Bank",
            icon: 'bi-bank',
            path: organization_kudos_rewards_bank_awards_path(current_organization),
            policy_check: -> { policy(:kudos).view_dashboard? },
            coming_soon: false
          },
          {
            label: "#{company_label_plural('kudos_point', 'Kudos Point')} Economy",
            icon: 'bi-sliders',
            path: organization_kudos_rewards_economy_path(current_organization),
            policy_check: -> { policy(:kudos).view_dashboard? },
            coming_soon: false
          }
        ]
      },
      {
        label: 'Admin/Explore MAAP(s)',
        icon: 'bi-gear',
        section: 'admin_explore_maps',
        items: [
          {
            label: 'Milestones & Abilities',
            icon: 'bi-award',
            path: organization_abilities_path(current_organization),
            policy_check: -> { policy(current_company).view_abilities? },
            coming_soon: false
          },
          {
            label: 'Assignments',
            icon: 'bi-list-check',
            path: organization_assignments_path(current_organization),
            policy_check: -> { policy(current_company).view_assignments? },
            coming_soon: false
          },
          {
            label: 'Positions',
            icon: 'bi-briefcase-fill',
            path: organization_positions_path(current_organization),
            policy_check: -> { current_organization.present? && policy(current_organization).show? },
            coming_soon: false
          },
          {
            label: 'Seats',
            icon: 'bi-briefcase',
            path: organization_seats_path(current_organization),
            policy_check: -> { policy(current_company).view_seats? },
            coming_soon: false
          }
        ]
      },
      {
        label: 'Admin',
        icon: 'bi-gear',
        section: 'admin',
        items: [
          {
            label: 'Aspirational Values',
            icon: 'bi-star',
            path: organization_aspirations_path(current_organization),
            policy_check: -> { policy(current_company).view_aspirations? },
            coming_soon: false
          },
          {
            label: 'Position Comparison',
            icon: 'bi-layout-split',
            path: organization_position_comparison_path(current_organization),
            policy_check: -> { policy(:eligibility_requirement).index? },
            coming_soon: false
          },
          {
            label: "#{current_company.name} Preferences",
            icon: 'bi-sliders',
            path: edit_organization_company_preference_path(current_organization),
            policy_check: -> { policy(current_company).view_company_preferences? },
            coming_soon: false
          },
          {
            label: 'Prompt Templates',
            icon: 'bi-file-text',
            path: organization_prompt_templates_path(current_organization),
            policy_check: -> { policy(current_company).view_prompt_templates? },
            coming_soon: false
          },
          {
            label: 'Bulk Events',
            icon: 'bi-upload',
            path: organization_bulk_sync_events_path(current_organization),
            policy_check: -> { policy(current_company).view_bulk_sync_events? },
            coming_soon: false
          },
          {
            label: 'Bulk Downloads',
            icon: 'bi-download',
            path: organization_bulk_downloads_path(current_organization),
            policy_check: -> { policy(current_company).view_bulk_sync_events? },
            coming_soon: false
          },
          {
            label: 'Slack Settings',
            icon: 'bi-slack',
            path: organization_slack_path(current_organization),
            policy_check: -> { policy(current_organization).view_slack_settings? },
            coming_soon: false
          },
          {
            label: 'Integrations',
            icon: 'bi-plug',
            path: organization_integrations_path(current_organization),
            policy_check: -> { policy(current_organization).show? },
            coming_soon: false
          },
          {
            label: 'Value',
            icon: 'bi-graph-up-arrow',
            path: organization_value_path(current_organization),
            policy_check: -> { policy(current_organization).show? },
            coming_soon: false
          },
          {
            label: 'Billing',
            icon: 'bi-receipt',
            path: organization_billing_path(current_organization),
            policy_check: -> { policy(current_organization).view_billing? },
            coming_soon: false
          }
        ]
      },
      {
        label: 'Beta',
        icon: 'bi-lightning',
        section: 'beta',
        items: [
          {
            label: 'Insights',
            icon: 'bi-bar-chart-line',
            path: organization_insights_path(current_organization),
            policy_check: -> { policy(current_company).show? },
            coming_soon: false
          },
          {
            label: 'Eligibility Requirements',
            icon: 'bi-check2-circle',
            path: organization_eligibility_requirements_path(current_organization),
            policy_check: -> { policy(:eligibility_requirement).index? },
            coming_soon: false
          },
          {
            label: 'Assignment Experience Survey',
            icon: 'bi-clipboard2-check',
            path: organization_assignment_survey_path(current_organization),
            policy_check: -> { current_company_teammate&.employed? && policy(current_company).show? },
            coming_soon: false
          },
          {
            label: 'Position Suggestions',
            icon: 'bi-chat-left-quote',
            path: organization_position_suggestions_path(current_organization),
            policy_check: -> { policy(PositionSuggestion).index? },
            coming_soon: false
          },
          {
            label: 'Talent Density',
            icon: 'bi-people',
            path: organization_talent_density_path(current_organization),
            policy_check: -> { policy(current_organization).talent_density? },
            coming_soon: false
          },
          {
            label: 'Suggest MAAP changes',
            icon: 'bi-chat-dots',
            path: organization_seat_suggestion_path(current_organization),
            policy_check: -> { policy(current_organization).seat_suggestion? },
            coming_soon: false
          }
        ]
      },
      {
        label: 'Help Improve OG',
        icon: 'bi-lightbulb',
        path: begin
          about_me_path = about_me_organization_company_teammate_path(current_organization, current_company_teammate)
          company_name = current_company&.name || current_organization&.name || 'OurGruuv'
          interest_submissions_path(return_url: about_me_path, return_text: "back to #{company_name}'s Gruuv")
        end,
        section: nil
      }
    ]
  end
  
  # Check if a navigation item is active.
  # - Link without query params: active when path matches (or path prefix), regardless of current request query.
  # - Link with query params: active only when path matches and current request query params equal the link's.
  def nav_item_active?(path)
    return false unless path

    path_str = path.to_s
    path_only = path_str.split('?').first
    link_query = path_str.include?('?') ? path_str.split('?', 2).last : nil

    path_match = request.path == path_only || request.path.start_with?("#{path_only}/")

    if link_query.blank?
      path_match
    else
      path_match && nav_query_params_match?(link_query, request)
    end
  end

  # Check if a nav item is active, using optional active_check proc when present.
  def nav_item_active_for?(item)
    return false unless item
    if item[:active_check]
      item[:active_check].call
    else
      nav_item_active?(item[:path])
    end
  end

  # My Check-In is active on the bulk check-ins page and check-in status (review_most_recent) for this teammate only.
  def nav_my_check_in_item_active?
    return false unless current_organization && current_company_teammate
    return false unless controller_name == 'check_ins'

    ct_param = params[:company_teammate_id].to_s
    on_this_teammate = ct_param == 'my' || ct_param == current_company_teammate.id.to_s
    return false unless on_this_teammate

    %w[show update review_most_recent save_and_redirect].include?(action_name)
  end

  # Prompts (My Growth Plan) item is active on prompts index redirect target (own Whole person),
  # or when editing own prompt.
  def nav_prompts_item_active?
    return false unless current_organization
    prompts_index = organization_prompts_path(current_organization)
    return true if request.path == prompts_index

    if current_company_teammate
      whole_person = my_growth_whole_person_organization_company_teammate_path(
        current_organization, current_company_teammate
      )
      return true if request.path == whole_person
    end

    edit_match = request.path.match(%r{\A/organizations/[^/]+/prompts/(\d+)/edit\z})
    return false unless edit_match
    prompt = Prompt.find_by(id: edit_match[1])
    return false unless prompt && current_company_teammate
    prompt.company_teammate_id == current_company_teammate.id
  end

  # My Goals item is active only when URL has owner_id=CompanyTeammate_<current_company_teammate.id>.
  def nav_goals_item_active?
    return false unless current_organization
    goals_path_only = organization_goals_path(current_organization).split('?').first
    return false unless request.path == goals_path_only
    return false unless current_company_teammate
    request.query_parameters['owner_id'] == "CompanyTeammate_#{current_company_teammate.id}"
  end

  def nav_my_team_goals_item_active?
    return false unless current_organization
    goals_path_only = organization_goals_path(current_organization).split('?').first
    return false unless request.path == goals_path_only

    request.query_parameters['owner_id'] == 'all_my_teams'
  end

  def nav_my_department_goals_item_active?
    return false unless current_organization
    goals_path_only = organization_goals_path(current_organization).split('?').first
    return false unless request.path == goals_path_only

    request.query_parameters['owner_id'] == 'my_department'
  end

  def nav_my_employees_goals_item_active?
    return false unless current_organization
    goals_path_only = organization_goals_path(current_organization).split('?').first
    return false unless request.path == goals_path_only

    owner_id = request.query_parameters['owner_id']
    owner_id == 'my_employees' || owner_id == 'my_employees_hierarchy'
  end
  
  # Check if a section has any active items
  def section_has_active_item?(section_items)
    return false unless section_items
    section_items.any? { |item| nav_item_active_for?(item) }
  end
  
  # Filter navigation items by permissions
  def visible_nav_items(section_items)
    return [] unless section_items
    
    section_items.select do |item|
      next false if item[:policy_check].nil?
      
      begin
        item[:policy_check].call
      rescue => e
        Rails.logger.error "Navigation policy check failed: #{e.message}"
        false
      end
    end
  end
  
  # Get visible navigation structure (filtered by permissions)
  def visible_navigation_structure
    structure = navigation_structure
    
    structure.map do |section|
      if section[:items]
        visible_items = visible_nav_items(section[:items])
        # Only include section if it has visible items or is Dashboard
        if section[:label] == 'Dashboard' || visible_items.any?
          section.merge(items: visible_items)
        else
          nil
        end
      else
        # Standalone items (section: nil) - check policy if present
        if section[:policy_check]
          begin
            if section[:policy_check].call
              section
            else
              nil
            end
          rescue => e
            Rails.logger.error "Navigation policy check failed: #{e.message}"
            nil
          end
        else
          section
        end
      end
    end.compact
  end

  # --- Page context (breadcrumb + optional browser "Previous page") ---
  # Parent [label, url] for organizations/comments#index (polymorphic commentable).
  def comments_index_parent_crumb(organization, commentable)
    return [nil, nil] if organization.blank? || commentable.blank?

    case commentable
    when Assignment
      [commentable.title, organization_assignment_path(organization, commentable)]
    when Ability
      [commentable.name, organization_ability_path(organization, commentable)]
    when Aspiration
      [commentable.name, organization_aspiration_path(organization, commentable)]
    when Position
      [commentable.display_name, organization_position_path(organization, commentable)]
    when Title
      [commentable.display_name, organization_title_path(organization, commentable)]
    when ::Observation
      label = commentable.story.to_s.truncate(60).presence || "Observation ##{commentable.id}"
      [label, organization_observation_path(organization, commentable)]
    when Block
      document = commentable.document
      [document.title, organization_clarity_document_path(organization, document)]
    else
      [nil, nil]
    end
  end

  # Explicit in-app return: arrow + muted link (no breadcrumb / no Previous control).
  def nav_return_back(url:, text: nil)
    return "".html_safe if url.blank?

    label = text.presence || "Return"
    link_to(url, class: "go-back-link") do
      safe_join([tag.i(class: "bi bi-arrow-left me-2"), h(label)], "")
    end
  end

  # First breadcrumb segment for an organization: label is org name, link goes to Start Here (not org#show).
  def nav_organization_breadcrumb_crumb(organization)
    return nil if organization.blank?

    { label: organization.display_name, url: organization_start_here_path(organization) }
  end

  # No trusted return URL: optional browser Back (history.back) + breadcrumb, gated by JS for Back visibility.
  # Always prefixes the org display name linking to Start Here (`organization_start_here_path`).
  # + `crumbs`: tail only — [{ label: "…", url: "/path" }, …, { label: "Current", url: nil }]; last item is current page.
  # Requires at least one tail crumb (must not be empty).
  def nav_hierarchy_with_previous(organization:, crumbs:)
    base = nav_organization_breadcrumb_crumb(organization)
    return "".html_safe unless base

    tail = normalize_page_crumbs(crumbs)
    return "".html_safe if tail.empty?

    normalized = [base] + tail

    content_tag(:div, class: "page-context-nav") do
      safe_join(
        [
          hierarchy_history_back_group,
          hierarchy_breadcrumb_nav(normalized)
        ],
        ""
      )
    end
  end

  private

  def nav_query_params_match?(link_query, request)
    # Use parse_nested_query so array params (e.g. privacy[]=a&privacy[]=b) match request.query_parameters
    link_params = Rack::Utils.parse_nested_query(link_query)
    request_params = request.query_parameters
    link_params == request_params
  end

  def normalize_page_crumbs(crumbs)
    Array(crumbs).filter_map do |entry|
      next if entry.blank?

      hash = entry.respond_to?(:symbolize_keys) ? entry.symbolize_keys : entry
      label = hash[:label]
      next if label.blank?

      { label: label.to_s, url: hash[:url].presence }
    end
  end

  def hierarchy_breadcrumb_nav(crumbs)
    content_tag(:nav, class: "page-context-nav__breadcrumb", "aria-label": "Breadcrumb") do
      content_tag(:ol, class: "breadcrumb page-context-breadcrumb mb-0") do
        safe_join(
          crumbs.each_with_index.map do |crumb, index|
            hierarchy_breadcrumb_li(crumb, last: index == crumbs.length - 1)
          end,
          ""
        )
      end
    end
  end

  def hierarchy_breadcrumb_li(crumb, last:)
    label = h(crumb[:label])
    url = crumb[:url]
    li_class = ["breadcrumb-item"]
    li_class << "active" if last

    options = { class: li_class.join(" ") }
    options[:"aria-current"] = "page" if last

    content_tag(:li, **options) do
      if last || url.blank?
        label
      else
        link_to(label, url, class: "text-reset text-decoration-none")
      end
    end
  end

  def hierarchy_history_back_group
    content_tag(
      :div,
      class: "page-context-nav__history d-none align-items-center",
      data: { controller: "navigation-previous" }
    ) do
      safe_join(
        [
          content_tag(
            :button,
            safe_join([tag.i(class: "bi bi-arrow-left page-context-nav__history-icon"), " ", "Back"], ""),
            type: "button",
            class: "btn btn-link btn-sm text-muted text-decoration-none p-0 page-context-nav__history-back",
            data: { action: "click->navigation-previous#goBack" },
            aria: { label: "Back" }
          ),
          content_tag(:span, "|", class: "page-context-nav__divider text-muted", "aria-hidden": "true")
        ],
        ""
      )
    end
  end
end

