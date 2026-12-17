# frozen_string_literal: true

module Organizations::OgAcademyHelper
  OG_MASTER_ABILITY_NAME = "OG Mastery"

  MILESTONE_TRUST_PHRASES = {
    1 => "with only a small amount of assistance",
    2 => "with no assistance, and as a trusted mentor to others",
    3 => "as an expert within this discipline",
    4 => "at an expert level while setting the tone for the entire company",
    5 => "as an industry-recognized expert whose work elevates the community"
  }.freeze

  MILESTONE_STATUS_VERBS = {
    1 => "Demonstrated",
    2 => "Advanced",
    3 => "Expert",
    4 => "Coach",
    5 => "Industry-Recognized"
  }.freeze

  def og_academy_home_options(organization, company_teammate, casual)
    org_name = organization.name.presence || "Company"
    options = [
      ["og_academy", "OG Academy", "bi-mortarboard", "Stay oriented here while you build habits."],
      ["start_here", "Start Here dashboard", "bi-house-door", "Fully configurable widgets for power users."],
      ["one_on_one_hub", "#{casual}'s One Clarity Action", "bi-link-45deg", "Focused on you and your weekly rhythm."],
      (company_teammate.has_direct_reports? ? ["protect_flow", "OG Health / employees", "bi-people-fill", "Lead with employee health in view."] : nil),
      ["goals", "#{casual}'s goals", "bi-bullseye", "Jump into their goals and confidence checks."],
      ["about_me", "About #{casual}", "bi-person", "Full About Me health dashboard."],
      ["my_growth_experiences", "My Growth · Experiences", "bi-briefcase", "Assignment experiences and growth path."],
      ["my_growth_abilities", "My Growth · Abilities", "bi-award", "Ability milestones and mileage."],
      ["my_growth_goals", "My Growth · Goals", "bi-flag", "Goals owned for growth tracking."],
      ["kudos", "#{org_name} Kudos", "bi-gift", "Company kudos wall and public recognition."],
      ["company_goals", "#{org_name} Goals", "bi-diagram-3", "Company-wide goals hierarchy."],
      ["celebrate_milestones", "Celebrate Milestones", "bi-trophy", "Recently earned Ability milestones."]
    ]
    options.compact
  end

  def og_academy_milestone_heading(level)
    verb = MILESTONE_STATUS_VERBS[level.level] || "Milestone #{level.level}"
    "#{OG_MASTER_ABILITY_NAME} @ Milestone #{level.level} #{verb}"
  end

  def og_academy_milestone_trust_caption(level, casual_name, earned: false)
    phrase = MILESTONE_TRUST_PHRASES[level.level] || "with the right amount of support"
    practice = level.title.to_s
    ability = OG_MASTER_ABILITY_NAME
    prefix = "Milestone #{level.level} of #{ability} means I, OG, "
    suffix = "entrust #{casual_name} to execute #{ability} #{phrase}. At this Milestone, we have demonstrated #{practice}."

    if earned
      "#{prefix}#{suffix}"
    else
      observing = "am observing #{casual_name} to see them demonstrate #{ability} so that I can..."
      safe_join(
        [
          prefix,
          content_tag(
            :span,
            observing,
            class: "badge rounded-pill border border-warning text-warning-emphasis bg-transparent text-wrap fw-normal align-middle"
          ),
          " ",
          suffix
        ]
      )
    end
  end

  def og_academy_milestone_examples_caption
    "Usually Milestone attainment is not a pure checklist… usually there are examples of what it means to have demonstrated that Milestone. However, in this example Milestone we are tracking what you've done in OG to automate the process and give you a feel for what it's like to earn Milestones while guiding you towards OG Mastery… which is the mastery of continuous clarity and unfading growth for you, your employees, and the team overall."
  end

  # Levels to render as accordion bodies: open only the earliest incomplete, visible level.
  def og_academy_level_open?(level, progress)
    current = progress.current_level
    return false unless current

    level.level == current.level
  end

  # Active = started / not completed / not archived (goal_state active on EH items).
  # Healthy active = those with a recent confidence check (EH healthy).
  # Completed recent = goals completed in the COMPLETED_GOAL_WINDOW_DAYS window.
  def og_academy_goals_caption_counts(goal_eh_records)
    items = GoalsHealthEngagementHealthSupport.items_for(goal_eh_records)
    active_items = items.reject { |record| record.inputs.to_h["goal_state"].to_s == "completed" }
    completed_recent = items.count { |record| record.inputs.to_h["goal_state"].to_s == "completed" }
    healthy_active = active_items.count { |record| record.status.to_s == EngagementHealth::HEALTHY }

    {
      active: active_items.size,
      healthy_active: healthy_active,
      completed_recent: completed_recent
    }
  end

  def og_academy_ogos_received_caption(count)
    days = Observations::HealthRecency::RECENCY_DAYS
    "#{count} #{'OGO'.pluralize(count)} received in the past #{days} days"
  end

  # Check-in card first line: timed mid-flow stall replaces % clear when present.
  # Returns [stall_or_nil, caption_string].
  def og_academy_check_in_primary_caption(
    clarity_records:,
    action_breakdown:,
    teammate:,
    viewer:,
    employee_name:,
    manager_name:
  )
    stall = CheckIns::OpenStallFinder.worst_for(clarity_records)
    if stall
      return [
        stall,
        og_academy_check_in_stall_caption(
          stall,
          teammate: teammate,
          viewer: viewer,
          employee_name: employee_name,
          manager_name: manager_name
        )
      ]
    end

    caption =
      if action_breakdown.present? && action_breakdown.total_slots.to_i.positive?
        "#{format_percent_clear(action_breakdown.ok_percentage)}% clear"
      else
        "No clarity data yet"
      end
    [nil, caption]
  end

  def og_academy_check_in_stall_caption(stall, teammate:, viewer:, employee_name:, manager_name:)
    case stall.kind
    when :stale_review
      "Review waiting — #{stall.days}d"
    when :asymmetric
      waiting_on = og_academy_stall_waiting_on_label(
        stall,
        teammate: teammate,
        viewer: viewer,
        employee_name: employee_name,
        manager_name: manager_name
      )
      "Waiting on #{waiting_on} — #{stall.days}d"
    else
      "Check-in waiting — #{stall.days}d"
    end
  end

  def og_academy_stall_waiting_on_label(stall, teammate:, viewer:, employee_name:, manager_name:)
    case stall.waiting_on
    when :employee
      viewer.present? && viewer.id == teammate.id ? "you" : employee_name
    when :manager
      og_academy_viewer_is_subject_manager?(teammate, viewer) ? "you" : manager_name
    else
      employee_name
    end
  end

  def og_academy_viewer_is_subject_manager?(teammate, viewer)
    return false if viewer.blank? || teammate.blank?

    company = teammate.organization
    root = company.respond_to?(:root_company) ? (company.root_company || company) : company
    manager_person = Goals::HealthManagerPerson.for(teammate, company: root)
    manager_person.present? && manager_person.id == viewer.person_id
  end


  def og_academy_goals_caption(counts)
    active = counts[:active].to_i
    healthy_active = counts[:healthy_active].to_i
    completed_recent = counts[:completed_recent].to_i
    window_days = EngagementHealth::Thresholds::COMPLETED_GOAL_WINDOW_DAYS

    if active.zero?
      return safe_join([
        content_tag(:strong, active),
        " active. ",
        content_tag(:strong, completed_recent),
        " completed in #{window_days} days."
      ])
    end

    safe_join([
      content_tag(:strong, active),
      " active, ",
      content_tag(:strong, healthy_active),
      " with recent confidence. ",
      content_tag(:strong, completed_recent),
      " completed in #{window_days} days."
    ])
  end

  # Expand control under a Quick Start teammate. Names hidden views already on the row would not show.
  def og_academy_show_all_links_label(teammate, viewer: current_company_teammate)
    if viewer.present? && viewer.id == teammate.id
      "Show all of my views: Grow by Abilities, profile, and more"
    else
      casual = teammate.person&.casual_name.to_s.presence || "their"
      "Show all of #{casual}'s views: Grow by Abilities, profile, and more"
    end
  end

  # Explore row between Quick Start and OG Mastery: MAAP browse destinations.
  def og_academy_explore_links(organization)
    [
      ["Milestones", celebrate_milestones_organization_path(organization)],
      ["Abilities", organization_abilities_path(organization)],
      ["Assignments", organization_assignments_path(organization)],
      ["Positions", organization_positions_path(organization)]
    ]
  end

  # First letter oversized (dropcap-style) for Explore button labels.
  def og_academy_explore_dropcap_label(word)
    word = word.to_s
    return word if word.blank?

    first = word[0]
    rest = word[1..]
    safe_join([
      content_tag(:span, first, class: "fs-4 fw-semibold lh-1 align-middle"),
      content_tag(:span, rest, class: "fs-6 align-middle")
    ])
  end

  def og_academy_criterion_completion_popover_html(criterion)
    return nil unless criterion.done

    when_text = if criterion.attained_at.present?
                  format_date_in_user_timezone(criterion.attained_at)
                else
                  "Date not recorded"
                end

    content_tag(:div, class: "small text-start") do
      safe_join([
        content_tag(:p, class: "mb-2") do
          safe_join([content_tag(:strong, "What: "), ERB::Util.html_escape(criterion.what.presence || criterion.label)])
        end,
        content_tag(:p, class: "mb-2") do
          safe_join([content_tag(:strong, "When: "), ERB::Util.html_escape(when_text)])
        end,
        content_tag(:p, class: "mb-0") do
          safe_join([content_tag(:strong, "Why it matters: "), ERB::Util.html_escape(criterion.why_important.to_s)])
        end
      ])
    end
  end

  # Where the teammate can act on an incomplete criterion.
  # Returns a path string, or nil when only a hover explanation is appropriate.
  def og_academy_criterion_path_for(criterion, organization:, company_teammate:)
    return nil if criterion.done

    case criterion.key.to_sym
    when :check_in_types, :check_in_depth
      up_next_organization_company_teammate_check_ins_path(organization, company_teammate)
    when :published_ogo, :observe_three, :four_ratings
      select_type_organization_observations_path(organization)
    when :added_goal, :linked_goals
      select_create_organization_goals_path(organization, for_company_teammate_id: company_teammate.id)
    when :confidence_checks
      my_growth_goals_organization_company_teammate_path(organization, company_teammate)
    when :notifications
      organization_company_teammate_notifications_path(organization, company_teammate)
    when :visited_my_growth, :real_milestone
      my_growth_abilities_organization_company_teammate_path(organization, company_teammate)
    when :visited_my_one_thing
      organization_company_teammate_one_on_one_link_path(organization, company_teammate)
    when :sent_feedback_request
      new_organization_feedback_request_path(organization)
    when :responded_to_feedback_request
      ogos_feedback_requests_organization_company_teammate_path(organization, "me")
    when :visited_teammates_index, :visited_teammate_internals
      organization_employees_path(organization, spotlight: "teammate_tenures")
    when :visited_insights_and_billing
      organization_insights_path(organization)
    when :maap_comment, :maap_edits
      organization_positions_path(organization)
    when :employment_stewardship
      organization_seats_path(organization)
    end
  end
end
