# frozen_string_literal: true

module OrganizationSitemap
  module Registry

    module_function

    def section_definitions
      @section_definitions ||= [
        home_and_tools_section,
        inboxes_section,
        about_me_section,
        observations_section,
        goals_section,
        check_ins_section,
        teammate_directory_section,
        celebrate_milestones_section,
        huddles_section,
        insights_section,
        kudos_center_section,
        admin_explore_maap_section,
        admin_section,
        beta_section
      ].freeze
    end

    def home_and_tools_section
      {
        label: "Home & Tools",
        icon: "bi-house",
        pages: [
          page(
            key: :og_academy,
            label: "OG Academy",
            icon: "bi-mortarboard",
            path: ->(ctx) { ctx.organization_og_academy_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.organization).show? },
            goal: "Orientation home: Quick Start actions, practice milestones that teach how Ability milestones work, and start-page choice.",
            synonyms: %w[og academy university onboarding get started orientation milestones learn]
          ),
          page(
            key: :start_here,
            label: "Start Here",
            icon: "bi-house-door",
            path: ->(ctx) { ctx.organization_start_here_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.organization).show? },
            goal: "Your personalized landing page with shortcuts to the parts of OurGruuv you use most.",
            synonyms: %w[start here home landing dashboard widgets]
          ),
          page(
            key: :search,
            label: "Search",
            icon: "bi-search",
            path: ->(ctx) { ctx.organization_search_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.company).view_search? },
            goal: "Find people, records, and pages across your organization.",
            synonyms: %w[search find lookup]
          ),
          page(
            key: :sitemap,
            label: "Sitemap",
            icon: "bi-map",
            path: ->(ctx) { ctx.organization_sitemap_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.organization).show? },
            goal: "Browse every page you can access in this organization, with descriptions and search keywords.",
            synonyms: %w[sitemap site map pages navigation directory all pages]
          )
        ]
      }
    end

    def inboxes_section
      {
        label: "Inboxes",
        icon: "bi-inboxes",
        pages: [
          page(
            key: :inboxes,
            label: "Inboxes",
            icon: "bi-inboxes",
            path: ->(ctx) { ctx.organization_inboxes_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.organization).inboxes? },
            goal: "Open the list of queues that still need a look or a decision.",
            synonyms: %w[inboxes inbox queues todo get shit done]
          ),
          page(
            key: :get_shit_done,
            label: "Get Shit Done",
            icon: "bi-lightning-charge",
            path: ->(ctx) { ctx.organization_get_shit_done_path(ctx.organization) },
            policy: ->(ctx) { ctx.teammate.present? && ctx.policy(ctx.teammate).view_check_ins? },
            goal: "See what needs your attention across observations, check-ins, goals, and other pending work.",
            synonyms: %w[get shit done gsd pending todos action items]
          ),
          page(
            key: :something_interesting,
            label: "Something Interesting",
            icon: "bi-stars",
            path: ->(ctx) { ctx.something_interesting_organization_get_shit_done_path(ctx.organization) },
            policy: ->(ctx) { ctx.teammate.present? && ctx.policy(ctx.teammate).view_check_ins? },
            goal: "Catch up on notable changes and activity since you last visited.",
            synonyms: %w[something interesting updates activity feed whats new]
          ),
          page(
            key: :coach_inbox,
            label: "Coach Inbox",
            icon: "bi-inbox",
            path: ->(ctx) { ctx.organization_coach_inbox_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.organization).coach_inbox? },
            goal: "See outstanding coachables across check-ins, OGOs, goals, and expectation alignment — and prepare to nudge.",
            synonyms: %w[coach inbox nudges encourage outstanding rollout coachables]
          ),
          page(
            key: :maap_cleanup_inbox,
            label: "MAAP Cleanup Inbox",
            icon: "bi-clipboard2-check",
            path: ->(ctx) { ctx.organization_maap_cleanup_inbox_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.organization).maap_cleanup_inbox? },
            goal: "See MAAP cleanup items still open — seat/position mismatches, submitted proposals, and required Assignments a teammate is not holding.",
            synonyms: %w[maap cleanup inbox seat position mismatch tenure alignment clean maap required assignment missing]
          ),
          page(
            key: :milestone_integrity_inbox,
            label: "Milestone Integrity",
            icon: "bi-shield-check",
            path: ->(ctx) { ctx.organization_milestone_integrity_inbox_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.organization).milestone_integrity_inbox? },
            goal: "Review milestone awards skipped without co-sign, and track awards still awaiting a co-signer.",
            synonyms: %w[milestone integrity cosign co-sign skipped awards moderation fairness]
          ),
          page(
            key: :expectations_compliance,
            label: "Expectations Compliance",
            icon: "bi-clipboard-check",
            path: ->(ctx) { ctx.organization_expectations_compliance_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.organization).expectations_compliance? },
            goal: "See who has signed their true job description and who is overdue for a signature.",
            synonyms: %w[expectations compliance jd sign job description signature true jd hygiene]
          ),
          page(
            key: :acknowledgement_nudges,
            label: "Acknowledgement nudges",
            icon: "bi-bell",
            path: ->(ctx) { ctx.organization_check_ins_acknowledgement_nudges_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.organization).check_ins_health? },
            goal: "See who still needs to acknowledge finalized check-ins and send Slack nudges.",
            synonyms: %w[acknowledgement nudges audit nudges maap acknowledgement check-in nudges]
          )
        ]
      }
    end

    def about_me_section
      {
        label: "About Me",
        icon: "bi-person",
        pages: [
          page(
            key: :about_me,
            label: ->(ctx) { "About #{ctx.casual_name}" },
            icon: "bi-person",
            path: ->(ctx) { ctx.about_me_organization_company_teammate_path(ctx.organization, ctx.teammate) },
            policy: ->(ctx) { ctx.teammate.present? && ctx.policy(ctx.teammate).view_check_ins? },
            goal: "See your current role, assignments, teams, recent OGOs, and public goals in one overview.",
            synonyms: %w[about me profile my profile teammate view internal view]
          ),
          page(
            key: :one_on_one_hub,
            label: "My One Clarity Action",
            icon: "bi-link-45deg",
            path: ->(ctx) { ctx.organization_company_teammate_one_on_one_link_path(ctx.organization, ctx.teammate) },
            policy: ->(ctx) {
              ctx.teammate.present? &&
                ctx.policy(OneOnOneLink.new(teammate: ctx.teammate)).show?
            },
            goal: "See the one clarity action that makes everything else easier or unnecessary.",
            synonyms: %w[1:1 one on one one-on-one weekly 1:1 1:1 hub one on ones my one thing one thing one clarity action clarity action my one clarity action]
          ),
          page(
            key: :my_check_in,
            label: "My Check-In",
            icon: "bi-clipboard-check",
            path: ->(ctx) { ctx.organization_company_teammate_check_ins_path(ctx.organization, ctx.teammate) },
            policy: ->(ctx) { ctx.teammate.present? && ctx.policy(ctx.teammate).view_check_ins? },
            goal: "Choose how to move toward clarity—one item at a time, in bulk, together at finalization, or by reviewing history.",
            synonyms: %w[check-in check in clarity check-in my check-in bulk check-in finalization]
          ),
          page(
            key: :ogos_involving_me,
            label: "OGO's involving me",
            icon: "bi-person",
            path: ->(ctx) {
              ctx.organization_observations_path(ctx.organization, involving_teammate_id: ctx.teammate&.id)
            },
            policy: ->(ctx) { ctx.teammate.present? && ctx.policy(ctx.company).view_observations? },
            goal: "Review observations and OGOs where you are the observer or observee.",
            synonyms: %w[ogos involving me my ogos my observations observations about me]
          ),
          page(
            key: :my_feedback_requests,
            label: "My Feedback Requests",
            icon: "bi-chat-dots",
            path: ->(ctx) {
              if ctx.teammate.present?
                ctx.ogos_feedback_requests_organization_company_teammate_path(ctx.organization, "me")
              else
                ctx.organization_feedback_requests_path(ctx.organization)
              end
            },
            policy: ->(ctx) { ctx.policy(ctx.company).view_feedback_requests? },
            goal: "See feedback requests you are waiting on, about you, or that you created.",
            synonyms: %w[feedback requests my feedback]
          ),
          page(
            key: :my_prompts,
            label: ->(ctx) { "My #{ctx.company_label_plural('prompt', 'Prompts')}" },
            icon: "bi-journal-text",
            path: ->(ctx) { ctx.organization_prompts_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.company).view_prompts? },
            goal: "Begin with the end — bring the whole person into OurGruuv via prompts and reflections.",
            synonyms: %w[prompts my prompts growth plan my growth plan whole person begin with the end]
          ),
          page(
            key: :my_goals,
            label: "My Goals",
            icon: "bi-bullseye",
            path: ->(ctx) {
              ctx.organization_goals_path(ctx.organization, owner_id: "CompanyTeammate_#{ctx.teammate.id}")
            },
            policy: ->(ctx) { ctx.policy(ctx.company).view_goals? },
            goal: "Track goals you own, including confidence checks and progress.",
            synonyms: %w[my goals goals I own personal goals]
          ),
          page(
            key: :all_goals,
            label: "All Goals",
            icon: "bi-bullseye",
            path: ->(ctx) { ctx.organization_goals_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.company).view_goals? },
            goal: "Browse and manage goals across the organization.",
            synonyms: %w[goals all goals company goals org goals]
          ),
          page(
            key: :notifications,
            label: "Notifications",
            icon: "bi-bell",
            path: ->(ctx) { ctx.organization_company_teammate_notifications_path(ctx.organization, ctx.teammate) },
            policy: ->(ctx) { ctx.teammate.present? },
            goal: "Manage daily and weekly digest notification preferences.",
            synonyms: %w[notifications digest daily digest weekly digest email preferences]
          ),
          page(
            key: :my_growth,
            label: "My Growth",
            icon: "bi-flask",
            path: ->(ctx) { ctx.my_growth_experiences_organization_company_teammate_path(ctx.organization, ctx.teammate) },
            policy: ->(ctx) { ctx.teammate.present? && ctx.policy(ctx.teammate).view_check_ins? },
            goal: "Explore growth experiences, abilities, goals, and position change options.",
            synonyms: %w[my growth growth experiences career growth development]
          ),
          page(
            key: :grow_by_abilities,
            label: "Grow by Abilities",
            icon: "bi-award",
            path: ->(ctx) { ctx.my_growth_abilities_organization_company_teammate_path(ctx.organization, ctx.teammate) },
            policy: ->(ctx) { ctx.teammate.present? && ctx.policy(ctx.teammate).complete_picture? },
            goal: "Track your ability milestones and growth; managers can also open another teammate's Grow by Abilities page from their profile to award milestones.",
            synonyms: %w[grow by abilities grow by skills abilities milestones award milestone]
          ),
          page(
            key: :my_huddles_about_me,
            label: "My Huddles",
            icon: "bi-person",
            path: ->(ctx) { ctx.my_huddles_path },
            policy: ->(ctx) { ctx.policy(Huddle).show? },
            goal: "See huddles you participate in and join upcoming sessions.",
            synonyms: %w[my huddles huddles I'm in participant huddles]
          )
        ]
      }
    end

    def observations_section
      {
        label: "Observations (OGO)",
        icon: "bi-eye",
        pages: [
          page(
            key: :add_new_ogo,
            label: "Add New OGO",
            icon: "bi-plus-circle",
            path: ->(ctx) { ctx.select_type_organization_observations_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.company).view_observations? },
            goal: "Create a new observation or OGO for a teammate.",
            synonyms: %w[add ogo new ogo new observation create observation give kudos]
          ),
          page(
            key: :organization_kudos,
            label: ->(ctx) { "#{ctx.org_display_name} Kudos" },
            icon: "bi-gift",
            path: ->(ctx) {
              ctx.organization_observations_path(
                ctx.organization,
                privacy: %w[public_to_company public_to_world],
                spotlight: "most_observed",
                view: "wall"
              )
            },
            policy: ->(ctx) { ctx.policy(ctx.company).view_observations? },
            goal: "Browse public kudos and celebrations shared across the company.",
            synonyms: %w[kudos wall company kudos public observations celebration]
          ),
          page(
            key: :all_observations,
            label: "All observations",
            icon: "bi-list-ul",
            path: ->(ctx) { ctx.organization_observations_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.company).view_observations? },
            goal: "Browse every observation you can access in the organization.",
            synonyms: %w[all observations ogos every observation observation list]
          ),
          page(
            key: :og_consult_to_find_ogos,
            label: "Consult OG to Find OGOs",
            icon: "bi-stars",
            path: ->(ctx) { ctx.organization_possible_observation_consults_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(::PossibleObservationConsult).index? },
            goal: "Paste or upload a transcript, confirm teammates, and excavate draft OGOs.",
            synonyms: %w[consult find ogos transcript paste upload excavate]
          )
        ]
      }
    end

    def goals_section
      {
        label: "Goals",
        icon: "bi-bullseye",
        pages: [
          page(
            key: :add_new_goals,
            label: "Add New Goals",
            icon: "bi-plus-circle",
            path: ->(ctx) { ctx.select_create_organization_goals_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.company).view_goals? },
            goal: "Choose personal, team, department, or company ownership, then create a single goal or bulk goals.",
            synonyms: %w[add goals new goals create goals bulk goals]
          ),
          page(
            key: :bulk_edit_goals,
            label: "Bulk Edit Goals",
            icon: "bi-table",
            path: ->(ctx) { ctx.organization_goals_bulk_edit_path(ctx.organization) },
            policy: ->(ctx) { ctx.teammate.present? && ctx.policy(ctx.company).view_goals? },
            goal: "Add and edit goals in a draft-friendly sheet with live saves.",
            synonyms: %w[bulk edit goals spreadsheet goals draft goals sheet]
          ),
          page(
            key: :my_personal_goals,
            label: "My personal goals",
            icon: "bi-bullseye",
            path: ->(ctx) {
              ctx.organization_goals_path(ctx.organization, owner_id: "CompanyTeammate_#{ctx.teammate.id}")
            },
            policy: ->(ctx) { ctx.policy(ctx.company).view_goals? },
            goal: "Track goals you own, including confidence checks and progress.",
            synonyms: %w[my personal goals goals I own personal goals]
          ),
          page(
            key: :my_team_goals,
            label: "My team goals",
            icon: "bi-people",
            path: ->(ctx) { ctx.organization_goals_path(ctx.organization, owner_id: "all_my_teams") },
            policy: ->(ctx) { ctx.policy(ctx.company).view_goals? },
            goal: "See goals owned by every team you belong to.",
            synonyms: %w[my team goals all my teams team owned goals]
          ),
          page(
            key: :my_department_goals,
            label: "My department goals",
            icon: "bi-building",
            path: ->(ctx) { ctx.organization_goals_path(ctx.organization, owner_id: "my_department") },
            policy: ->(ctx) { ctx.policy(ctx.company).view_goals? },
            goal: "See goals related to your department hierarchy, including team and company-visible personal goals.",
            synonyms: %w[my department goals department related goals]
          ),
          page(
            key: :my_employees_goals,
            label: "My employees' goals",
            icon: "bi-person-badge",
            path: ->(ctx) { ctx.organization_goals_path(ctx.organization, owner_id: "my_employees") },
            policy: ->(ctx) { ctx.policy(ctx.company).view_goals? },
            goal: "See active personal goals owned by your direct reports (or full reporting hierarchy via the filter).",
            synonyms: %w[my employees goals employee goals reports goals manager goals]
          ),
          page(
            key: :goals_hierarchy_map,
            label: "Goals Hierarchy Map",
            icon: "bi-diagram-3",
            path: ->(ctx) { ctx.organization_goal_impact_scanner_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.company).view_goals? },
            goal: "Scan company-visible goals and descendant confidence to judge higher-level impact.",
            synonyms: %w[goals hierarchy map goal impact scanner company goals hierarchy confidence rollup rocks]
          )
        ]
      }
    end

    def check_ins_section
      {
        label: "Check-ins",
        icon: "bi-clipboard-check",
        pages: [
          page(
            key: :check_ins_list,
            label: "Check-ins",
            icon: "bi-clipboard-check",
            path: ->(ctx) { ctx.organization_check_ins_path(ctx.organization) },
            policy: ->(ctx) { ctx.teammate.present? && ctx.policy(ctx.teammate).view_check_ins? },
            goal: "See required clarity check-ins you are responsible for, most urgent first.",
            synonyms: %w[check-ins check ins list clarity check-ins required check-ins my check-ins]
          )
        ]
      }
    end

    def teammate_directory_section
      {
        label: "Teammate Directory",
        icon: "bi-people",
        pages: [
          page(
            key: :view_teammates,
            label: "View Teammates",
            icon: "bi-people",
            path: ->(ctx) { ctx.organization_employees_path(ctx.organization, spotlight: "teammate_tenures") },
            policy: ->(ctx) { ctx.policy(Organization).show? },
            goal: "Find teammates, open profiles, and explore employment information.",
            synonyms: %w[teammates directory employees roster people list]
          ),
          page(
            key: :my_employees,
            label: "My Employees",
            icon: "bi-person-badge",
            path: ->(ctx) {
              ctx.organization_employees_path(
                ctx.organization,
                **MyEmployeesLink.path_params(manager_teammate_id: ctx.teammate&.id)
              )
            },
            policy: ->(ctx) {
              ctx.teammate&.has_direct_reports? && ctx.policy(Organization).show?
            },
            goal: "See direct and indirect reports you manage and jump to their profiles.",
            synonyms: %w[my employees direct reports reports manager view my team]
          ),
          page(
            key: :employee_hierarchy,
            label: "Employee Hierarchy",
            icon: "bi-diagram-3",
            path: ->(ctx) {
              ctx.organization_employees_path(
                ctx.organization,
                spotlight: "manager_distribution",
                status: %w[unassigned_employee assigned_employee],
                view: "vertical_hierarchy"
              )
            },
            policy: ->(ctx) { ctx.policy(Organization).show? },
            goal: "Visualize reporting relationships and manager distribution across the company.",
            synonyms: %w[hierarchy org chart reporting structure manager tree]
          )
        ]
      }
    end

    def celebrate_milestones_section
      {
        label: "Celebrate Milestones",
        icon: "bi-trophy",
        pages: [
          page(
            key: :celebrate_milestones,
            label: "Celebrate Milestones",
            icon: "bi-trophy",
            path: ->(ctx) { ctx.celebrate_milestones_organization_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.organization).show? },
            goal: "See team and individual milestone celebrations. Awarding one person starts from Award Milestone, OG Academy's Award a real milestone, or that teammate's Grow by Abilities page.",
            synonyms: %w[celebrate milestones recognition achievements]
          ),
          page(
            key: :award_milestone,
            label: "Award Milestone",
            icon: "bi-trophy",
            path: ->(ctx) { ctx.new_organization_teammate_milestone_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(TeammateMilestone).create? },
            goal: "Award one person's Ability milestone. Anyone can open this form. If you cannot award that person, the teammate picker is the stop.",
            synonyms: %w[award milestone award milestones certify milestone award ability milestone award]
          ),
          page(
            key: :bulk_award_milestones,
            label: "Bulk award milestones",
            icon: "bi-trophy",
            path: ->(ctx) { ctx.new_bulk_milestone_award_organization_company_teammate_path(ctx.organization, ctx.teammate) },
            policy: ->(ctx) { ctx.teammate.present? && ctx.policy(TeammateMilestone).create? },
            goal: "Manager override to award or adjust many milestones at once. Prefer one-time calibration when the teammate has no earned milestones yet, then Grow by Abilities and the teammate ability page.",
            synonyms: %w[bulk award milestones batch milestones bulk milestone override]
          )
        ]
      }
    end

    def huddles_section
      {
        label: "Huddles",
        icon: "bi-chat-dots",
        pages: [
          page(
            key: :all_huddles,
            label: "All Huddles",
            icon: "bi-chat-dots",
            path: ->(ctx) { ctx.organization_huddles_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(Huddle).show? },
            goal: "Open the list of huddle pages: your huddles, today's huddles, and huddles review.",
            synonyms: %w[huddles all huddles huddle series]
          ),
          page(
            key: :huddle_review,
            label: "Huddle Review",
            icon: "bi-graph-up",
            path: ->(ctx) { ctx.huddles_review_organization_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(ctx.organization).show? },
            goal: "Review huddle participation and outcomes for the organization.",
            synonyms: %w[huddle review huddles review team huddles]
          ),
          page(
            key: :my_huddles,
            label: "My Huddles",
            icon: "bi-person",
            path: ->(ctx) { ctx.my_huddles_path },
            policy: ->(ctx) { ctx.policy(Huddle).show? },
            goal: "See huddles you participate in and join upcoming sessions.",
            synonyms: %w[my huddles participant huddles]
          ),
          page(
            key: :todays_huddles,
            label: "Today's Huddles",
            icon: "bi-calendar-event",
            path: ->(ctx) { ctx.huddles_path },
            policy: ->(ctx) { ctx.policy(Huddle).show? },
            goal: "See huddles scheduled for today and join them quickly.",
            synonyms: %w[today huddles todays huddles scheduled huddles]
          ),
          page(
            key: :my_teams,
            label: "My Teams",
            icon: "bi-people-fill",
            path: ->(ctx) { ctx.my_teams_organization_path(ctx.organization) },
            policy: ->(ctx) { ctx.policy(Team).show? },
            goal: "See teams you belong to and open team pages.",
            synonyms: %w[my teams teams I am on team membership]
          )
        ]
      }
    end

    def insights_section
      {
        label: "Insights",
        icon: "bi-bar-chart-line",
        pages: [
          insights_page(:insights_directory, "Insights Directory", "bi-bar-chart-line", :organization_insights_path,
            policy: ->(ctx) { ctx.policy(ctx.company).show? },
            goal: "Browse organization-wide charts and reports grouped by object.",
            synonyms: %w[insights directory insights hub reports analytics]),
          insights_page(:og_scorecard, "OG Scorecard", "bi-table", :organization_insights_og_scorecard_path,
            goal: "See organization-wide observation scorecard metrics.",
            synonyms: %w[og scorecard scorecard observation scorecard]),
          insights_page(:who_is_doing_what, "Who is doing what", "bi-pie-chart", :organization_insights_who_is_doing_what_path,
            goal: "Understand how observation activity is distributed across the company.",
            synonyms: %w[who is doing what activity distribution]),
          insights_page(:check_ins_health, "Check-ins Health", "bi-heart-pulse", :organization_check_ins_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).check_ins_health? },
            goal: "Monitor clarity check-in health across employees and teams.",
            synonyms: %w[check-ins health check in health clarity health]),
          insights_page(:goals_health, "Goals Health", "bi-heart-pulse", :organization_goals_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).goals_health? },
            goal: "Monitor goal confidence check health and stale goals across the organization.",
            synonyms: %w[goals health goal health stale goals]),
          insights_page(:teams_health, "Teams Health", "bi-heart-pulse", :organization_teams_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).teams_health? },
            goal: "See which teams need Goal Confidence or owned-document attention.",
            synonyms: %w[teams health team health team goals health team document health]),
          insights_page(:teammates_health, "Teammates Health", "bi-heart-pulse", :organization_teammates_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).teammates_health? },
            goal: "See people Engagement Health by department (OGOs, goals, clarity check-ins, milestones), including No department.",
            synonyms: %w[teammates health people health engagement health no department]),
          insights_page(:milestones_health, "Milestones Health", "bi-heart-pulse", :organization_milestones_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).milestones_health? },
            goal: "Monitor required ability milestone coverage across employees.",
            synonyms: %w[milestones health milestone health ability milestones]),
          insights_page(:observations_health, "Observations Health", "bi-heart-pulse", :organization_observations_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).observations_health? },
            goal: "Monitor observation cadence and gaps across employees.",
            synonyms: %w[observations health ogo health observation cadence]),
          insights_page(:assignments_health, "Assignments Health", "bi-heart-pulse", :organization_assignments_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).assignments_health? },
            goal: "See Expectation Alignment Scores across assignments and refresh missing or stale scores.",
            synonyms: %w[assignments health assignment health expectation alignment]),
          insights_page(:values_health, "Values Health", "bi-heart-pulse", :organization_values_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).values_health? },
            goal: "See Expectation Alignment Scores across aspirational values and refresh missing or stale scores.",
            synonyms: %w[values health value health aspiration health expectation alignment]),
          insights_page(:abilities_health, "Abilities Health", "bi-heart-pulse", :organization_abilities_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).abilities_health? },
            goal: "See Expectation Alignment across abilities (scoring shell; calculation coming soon).",
            synonyms: %w[abilities health ability health expectation alignment]),
          insights_page(:positions_health, "Position Health", "bi-heart-pulse", :organization_positions_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).positions_health? },
            goal: "See Title Expectation Alignment across departments and refresh all title scores.",
            synonyms: %w[position health positions health title health title eas maap]),
          insights_page(:seats_health, "Seats Health", "bi-heart-pulse", :organization_seats_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).seats_health? },
            goal: "See whether the seat map accurately mirrors active people, open hiring, and seat states.",
            synonyms: %w[seats health seat health open seats job posting missing seats]),
          insights_page(:departments_health, "Departments Health", "bi-heart-pulse", :organization_departments_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).departments_health? },
            goal: "See Title, Position, and Assignment Expectation Alignment aggregated by department.",
            synonyms: %w[departments health department health expectation alignment]),
          insights_page(:protect_flow, "OG Health", "bi-shield-check", :organization_og_health_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).protect_flow? },
            goal: "Weekly per-person actions across health signals so managers protect flow — clarity, challenge, and feedback. Teammates without reports see their own health signals.",
            synonyms: %w[protect flow weekly focus team health one thing manager ritual thirty minutes overall health og health]),
          insights_page(:insights_observations, "Observations", "bi-eye", :organization_insights_observations_path,
            goal: "Explore observation trends and analytics.",
            synonyms: %w[insights observations observation analytics ogo insights]),
          insights_page(:insights_feedback_requests, "Feedback Requests", "bi-chat-square-text", :organization_insights_feedback_requests_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_feedback_requests? },
            goal: "Analyze feedback request volume and completion.",
            synonyms: %w[feedback request insights feedback analytics]),
          insights_page(:insights_og_consultations, "OG Consultations", "bi-robot", :organization_insights_og_consultations_path,
            policy: ->(ctx) { ctx.policy(ctx.company).show? },
            goal: "See which Consult OG kinds are run, who runs them, health-nudge send mix, and volume over time.",
            synonyms: %w[og consultations consult og maap clarity ogo search insights health nudges]),
          insights_page(:insights_seats, "Seats", "bi-person-workspace", :organization_insights_seats_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_seats? },
            goal: "See seat lifecycle and considered / open / filled coverage by department.",
            synonyms: %w[seats seat insights seat analytics open filled considered]),
          insights_page(:seats_titles_positions, "Titles & Positions", "bi-briefcase", :organization_insights_seats_titles_positions_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_seats? },
            goal: "Review title and position coverage across the organization.",
            synonyms: %w[titles positions title insights position insights]),
          insights_page(:insights_assignments, "Assignments", "bi-list-check", :organization_insights_assignments_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_assignments? },
            goal: "Analyze assignment coverage and utilization.",
            synonyms: %w[assignment insights assignments analytics]),
          insights_page(:insights_abilities, "Abilities", "bi-award", :organization_insights_abilities_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_abilities? },
            goal: "Analyze ability catalog coverage: defined milestones, assignments, updates, and OGO ratings.",
            synonyms: %w[ability insights abilities analytics]),
          insights_page(:insights_milestones, "Milestones", "bi-trophy", :organization_insights_milestones_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_abilities? },
            goal: "See milestones earned, momentum, notifications, and certificate engagement over time.",
            synonyms: %w[milestone insights milestones earned analytics]),
          insights_page(:insights_values, "Values", "bi-heart", :organization_insights_values_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_aspirations? },
            goal: "See which aspirational values are lived in OGOs, champions leaderboards, and values check-in clarity.",
            synonyms: %w[values insights aspirational values values champions values awards values clarity]),
          insights_page(:insights_goals, "Goals", "bi-bullseye", :organization_insights_goals_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_goals? },
            goal: "Explore goal trends and confidence patterns.",
            synonyms: %w[goal insights goals analytics]),
          insights_page(:insights_teams, "Teams", "bi-people", :organization_insights_teams_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_goals? },
            goal: "See team counts and week-over-week Team-owned goal activity.",
            synonyms: %w[team insights teams analytics team goals]),
          insights_page(:insights_departments, "Departments", "bi-diagram-3", :organization_insights_departments_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_titles? },
            goal: "See average assignments, abilities, and seats per department.",
            synonyms: %w[department insights departments analytics]),
          insights_page(:insights_prompts, "Prompts", "bi-journal-text", :organization_insights_prompts_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_prompts? },
            goal: "Review prompt usage and growth-plan activity.",
            synonyms: %w[prompt insights prompts analytics growth plan insights]),
          insights_page(:insights_huddles, "Huddles", "bi-chat-dots", :huddles_review_organization_path,
            goal: "Review huddle participation insights.",
            synonyms: %w[huddle insights huddles analytics]),
          insights_page(:insights_acknowledgements, "Acknowledgements", "bi-hand-thumbs-up", :organization_insights_acknowledgements_path,
            policy: ->(ctx) { ctx.policy(ctx.company).show? },
            goal: "Review acknowledgement responses on finalized check-ins.",
            synonyms: %w[acknowledgements acknowledge check-in acknowledgement insights]),
          insights_page(:check_ins_progress, "Check-ins Progress", "bi-bar-chart-steps", :organization_insights_check_ins_progress_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).check_ins_health? },
            goal: "Track clarity check-in progress across the organization over time.",
            synonyms: %w[check-ins progress check in progress clarity progress])
        ]
      }
    end

    def kudos_center_section
      {
        label: ->(ctx) { "#{ctx.company_label_plural('kudos_point', 'Kudos Point')} Center" },
        icon: "bi-coin",
        pages: [
          kudos_page(:kudos_center_directory, "Directory", "bi-coin", :organization_kudos_points_center_path,
            goal: "Open the list of points Center pages: balance, catalog, standings, bank, and economy.",
            synonyms: %w[kudos center kudos points center directory points center]),
          kudos_page(:kudos_balance, "My Balance", "bi-wallet2", :kudos_points_organization_company_teammate_path,
            goal: "See your kudos point balance and recent activity.",
            synonyms: %w[kudos balance my balance points balance wallet]),
          kudos_page(:rewards_catalog, "Rewards Catalog", "bi-gift", :organization_kudos_rewards_rewards_path,
            goal: "Browse rewards you can redeem with kudos points.",
            synonyms: %w[rewards catalog redeem rewards kudos rewards shop]),
          kudos_page(:leaderboard, ->(ctx) { "#{ctx.company_label_plural('kudos_point', 'Kudos Point')} Leader Board" },
            "bi-trophy", :organization_kudos_rewards_leaderboard_path,
            goal: "See who has earned the most kudos points in the organization.",
            synonyms: %w[leaderboard leader board kudos leaderboard top earners]),
          kudos_page(:kudos_bank, ->(ctx) { "#{ctx.company_label_plural('kudos_point', 'Kudos Point')} Bank" },
            "bi-bank", :organization_kudos_rewards_bank_awards_path,
            goal: "Review bank awards and kudos grants managed by admins.",
            synonyms: %w[kudos bank bank awards point bank]),
          kudos_page(:kudos_economy, ->(ctx) { "#{ctx.company_label_plural('kudos_point', 'Kudos Point')} Economy" },
            "bi-sliders", :organization_kudos_rewards_economy_path,
            goal: "Configure how kudos points are earned and spent.",
            synonyms: %w[kudos economy points economy kudos settings])
        ]
      }
    end

    def admin_explore_maap_section
      {
        label: "Explore MAAP",
        icon: "bi-diagram-3",
        pages: [
          maap_page(:maap_hub, "Explore MAAP", "bi-diagram-3", :organization_maap_hub_path,
            policy: ->(ctx) { ctx.organization.present? && ctx.policy(ctx.organization).show? },
            goal: "Jump to Milestones, Abilities, Assignments, and Positions and each of their views.",
            synonyms: %w[maap hub explore maap milestones abilities assignments positions catalog]),
          maap_page(:milestones_abilities, "Milestones & Abilities", "bi-award", :organization_abilities_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_abilities? },
            goal: "Browse and manage company abilities and milestones in the MAAP.",
            synonyms: %w[abilities ability milestones maap abilities milestones and abilities]),
          maap_page(:assignments, "Assignments", "bi-list-check", :organization_assignments_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_assignments? },
            goal: "Browse and manage seat assignments across the organization.",
            synonyms: %w[assignments assignment catalog maap assignments]),
          maap_page(:clarity_library, ->(ctx) { "#{ctx.organization.name.presence || 'Organization'} Library" }, "bi-journal-richtext", :organization_clarity_documents_path,
            policy: ->(ctx) { ctx.policy(Document).index? },
            goal: "Browse process and how-to documents that live next to Assignments.",
            synonyms: %w[clarity library documents handbooks og clarity library docs process clarity library]),
          maap_page(:clarity_albums, ->(ctx) { "#{ctx.organization.name.presence || 'Organization'} Library #{ctx.clarity_album_label_plural}" }, "bi-collection", :organization_clarity_albums_path,
            policy: ->(ctx) { ctx.policy(ClarityAlbum).index? },
            goal: "Browse Library documents by nested albums.",
            synonyms: %w[albums album folders folders collections boards labels clarity albums]),
          maap_page(:positions, "Positions", "bi-briefcase-fill", :organization_positions_path,
            policy: ->(ctx) { ctx.organization.present? && ctx.policy(ctx.organization).show? },
            goal: "Browse and manage positions that define roles in the MAAP.",
            synonyms: %w[positions position catalog maap positions roles]),
          maap_page(:seats, "Seats", "bi-briefcase", :organization_seats_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_seats? },
            goal: "Browse and manage seats that hold assignments and titles.",
            synonyms: %w[seats seat catalog maap seats]),
          maap_page(:titles, "Titles", "bi-briefcase-fill", :organization_titles_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).view_titles? },
            goal: "Browse and manage external titles linked to seats and positions.",
            synonyms: %w[titles title catalog job titles external titles]),
          maap_page(:aspirations, "Aspirational Values", "bi-star", :organization_aspirations_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_aspirations? },
            goal: "Define aspirational values that shape clarity check-ins and growth.",
            synonyms: %w[aspirations aspirational values values culture])
        ]
      }
    end

    def admin_section
      {
        label: "Admin",
        icon: "bi-gear",
        pages: [
          admin_page(:admin_directory, "Admin Directory", "bi-gear", :organization_admin_directory_path,
            policy: ->(ctx) { ctx.organization.present? && ctx.policy(ctx.organization).show? },
            goal: "Start from one list of company settings, data tools, and billing pages.",
            synonyms: %w[admin settings administration admin directory configuration]),
          admin_page(:departments, "Departments", "bi-diagram-3", :organization_departments_path,
            goal: "Manage departments used to organize teammates and MAAP records.",
            synonyms: %w[departments department structure org departments]),
          admin_page(:teams, "Teams", "bi-people", :organization_teams_path,
            goal: "Manage teams, membership, and team settings.",
            synonyms: %w[teams team management groups]),
          admin_page(:position_comparison, "Position Comparison", "bi-layout-split", :organization_position_comparison_path,
            policy: ->(ctx) { ctx.policy(:eligibility_requirement).index? },
            goal: "Compare positions side by side for hiring and growth planning.",
            synonyms: %w[position comparison compare positions side by side]),
          admin_page(:company_preferences, ->(ctx) { "#{ctx.company.name} Preferences" }, "bi-sliders",
            :edit_organization_company_preference_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_company_preferences? },
            goal: "Configure company-wide terminology, labels, and preferences.",
            synonyms: %w[company preferences settings configuration labels terminology]),
          admin_page(:prompt_templates, "Prompt Templates", "bi-file-text", :organization_prompt_templates_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_prompt_templates? },
            goal: "Manage reusable prompt templates for growth plans.",
            synonyms: %w[prompt templates template library growth templates]),
          admin_page(:bulk_events, "Bulk Events", "bi-upload", :organization_bulk_sync_events_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_bulk_sync_events? },
            goal: "Review bulk sync events and imports.",
            synonyms: %w[bulk events bulk sync imports sync events]),
          admin_page(:bulk_downloads, "Bulk Downloads", "bi-download", :organization_bulk_downloads_path,
            policy: ->(ctx) { ctx.policy(ctx.company).view_bulk_sync_events? },
            goal: "Download bulk exports of organization data.",
            synonyms: %w[bulk downloads exports data export download]),
          admin_page(:slack_settings, "Slack Settings", "bi-slack", :organization_slack_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).view_slack_settings? },
            goal: "Connect and configure Slack integration for this organization.",
            synonyms: %w[slack settings slack integration slack config]),
          admin_page(:integrations, "Integrations", "bi-plug", :organization_integrations_path,
            goal: "Call OurGruuv from MCP and HTTP: mint feedback links, tokens, and agent tools.",
            synonyms: %w[integrations api mcp mint feedback zapier webhook developer tokens]),
          admin_page(:value, "Value", "bi-graph-up-arrow", :organization_value_path,
            goal: "Review transparent value metrics for the organization.",
            synonyms: %w[value value metrics clarity value]),
          admin_page(:billing, "Billing", "bi-receipt", :organization_billing_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).view_billing? },
            goal: "Review value-based PEPM, cadence, and invoices for the organization.",
            synonyms: %w[billing invoice pepm subscription plan payment]),
          admin_page(:debug, "Debug", "bi-bug", :organization_debug_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).manage_employment? },
            goal: "Read-only integrity checklist: stale assignment tenures, archived records with open check-ins, Slack linking gaps, and nightly-healed check-in/employment drift.",
            synonyms: %w[debug integrity data health stale check-ins slack linking employment reconciliation])
        ]
      }
    end

    def beta_section
      {
        label: "Beta",
        icon: "bi-lightning",
        pages: [
          beta_page(:beta_insights, "Insights", "bi-bar-chart-line", :organization_insights_path,
            policy: ->(ctx) { ctx.policy(ctx.company).show? },
            goal: "Open the insights hub with links to analytics dashboards.",
            synonyms: %w[insights dashboard analytics hub]),
          beta_page(:eligibility_requirements, "Eligibility Requirements", "bi-check2-circle", :organization_eligibility_requirements_path,
            policy: ->(ctx) { ctx.policy(:eligibility_requirement).index? },
            goal: "Define eligibility requirements for positions and career paths.",
            synonyms: %w[eligibility requirements eligibility career requirements]),
          beta_page(:assignment_experience_survey, "Assignment Experience Survey", "bi-clipboard2-check", :organization_assignment_survey_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).assignment_survey? },
            goal: "Rate whether your assignments are understandable, possible, and relevant.",
            synonyms: %w[assignment experience survey clarity possible relevant]),
          beta_page(:position_suggestions, "Position Suggestions", "bi-chat-left-quote", :organization_position_suggestions_path,
            policy: ->(ctx) { ctx.policy(PositionSuggestion).index? },
            goal: "Suggest assignment and milestone changes on positions without editing MAAP directly.",
            synonyms: %w[position suggestions maap feedback manager suggestions assignment milestones]),
          beta_page(:talent_density, "Talent Density", "bi-people", :organization_talent_density_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).talent_density_explainer? },
            goal: "HR-led keeper-test ritual: managers record a private seat-fit stance. Employees can read that it exists; nobody ever sees their own rating.",
            synonyms: %w[talent density keeper test keeper-test swap seat fit hr ritual]),
          beta_page(:seat_suggestion, "Suggest MAAP changes", "bi-chat-dots", :organization_seat_suggestion_path,
            policy: ->(ctx) { ctx.policy(ctx.organization).seat_suggestion? },
            goal: "Chat to draft a Seat create proposal with linked Title, Position, Assignment, and Ability drafts when you do not yet know the MAAP shape.",
            synonyms: %w[suggest seat seat suggestion seat defense temporary seat define seat chat icp])
        ]
      }
    end

    def page(key:, label:, icon:, path:, policy:, goal:, synonyms: [])
      { key: key, label: label, icon: icon, path: path, policy: policy, goal: goal, synonyms: synonyms }
    end

    def insights_page(key, label, icon, route, goal:, synonyms: [], policy: nil)
      page(
        key: key,
        label: label,
        icon: icon,
        path: ->(ctx) { ctx.public_send(route, ctx.organization) },
        policy: policy || ->(ctx) { ctx.policy(ctx.company).view_observations? },
        goal: goal,
        synonyms: synonyms
      )
    end

    def kudos_page(key, label, icon, route, goal:, synonyms: [])
      page(
        key: key,
        label: label,
        icon: icon,
        path: ->(ctx) {
          args = route == :kudos_points_organization_company_teammate_path ? [ctx.organization, ctx.teammate] : [ctx.organization]
          ctx.public_send(route, *args)
        },
        policy: ->(ctx) { ctx.policy(:kudos).view_dashboard? },
        goal: goal,
        synonyms: synonyms
      )
    end

    def maap_page(key, label, icon, route, goal:, synonyms: [], policy: nil)
      page(
        key: key,
        label: label,
        icon: icon,
        path: ->(ctx) { ctx.public_send(route, ctx.organization) },
        policy: policy,
        goal: goal,
        synonyms: synonyms
      )
    end

    def admin_page(key, label, icon, route, goal:, synonyms: [], policy: nil)
      page(
        key: key,
        label: label,
        icon: icon,
        path: ->(ctx) { ctx.public_send(route, ctx.organization) },
        policy: policy || ->(ctx) { ctx.policy(ctx.organization).show? },
        goal: goal,
        synonyms: synonyms
      )
    end

    def beta_page(key, label, icon, route, goal:, synonyms: [], policy: nil, path_args: nil)
      page(
        key: key,
        label: label,
        icon: icon,
        path: ->(ctx) {
          args = path_args ? path_args.call(ctx) : [ctx.organization]
          ctx.public_send(route, *args)
        },
        policy: policy,
        goal: goal,
        synonyms: synonyms
      )
    end

  end
end
