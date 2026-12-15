module GoalsHelper
  include TerminologyHelper
  include AssociableGoalsHelper
  include GroupAvatarHelper

  DRAFT_AND_ACTIVE_STATUS_QUICK_FILTER = %w[draft active].freeze
  STATUS_QUICK_FILTER_CUSTOM_TOOLTIP =
    "Status must be set in Customize View".freeze

  # :all / :draft / :active when filters match a neat preset; :custom otherwise.
  def goal_status_quick_filter_selection(filters)
    statuses = Array(filters && filters[:status]).map(&:to_s).reject(&:blank?).uniq.sort
    return :all if statuses.empty? || statuses == DRAFT_AND_ACTIVE_STATUS_QUICK_FILTER.sort
    return :draft if statuses == %w[draft]
    return :active if statuses == %w[active]

    :custom
  end

  def goal_status_quick_filter_path(organization, selection, base: :index)
    path_params = params.except(
      :controller, :action, :page, :status, :show_completed, :show_deleted, :organization_id, :id
    ).permit!.to_h

    case selection.to_sym
    when :draft
      path_params[:status] = %w[draft]
    when :active
      path_params[:status] = %w[active]
    when :all
      path_params.delete("status")
      path_params.delete(:status)
    else
      raise ArgumentError, "Unknown status quick filter selection: #{selection}"
    end

    if base.to_sym == :bulk_edit
      organization_goals_bulk_edit_path(organization, path_params)
    else
      organization_goals_path(organization, path_params)
    end
  end

  def goal_badge_class(goal_type)
    case goal_type
    when 'inspirational_objective'
      'bg-primary'
    when 'qualitative_key_result'
      'bg-info'
    when 'quantitative_key_result'
      'bg-success'
    when 'progressive_outcome'
      'bg-success'
    else
      'bg-secondary'
    end
  end
  
  def timeframe_badge_class(timeframe)
    case timeframe
    when :now
      'bg-danger'
    when :next
      'bg-warning'
    when :later
      'bg-secondary'
    else
      'bg-secondary'
    end
  end
  
  def status_badge_class(status)
    case status
    when :draft
      'bg-secondary'
    when :active
      'bg-success'
    when :completed
      'bg-primary'
    when :cancelled
      'bg-danger'
    else
      'bg-secondary'
    end
  end
  
  def goal_category_label(goal)
    case goal.goal_category
    when :vision
      'Vision'
    when :objective
      'Objective'
    when :key_result
      'Key Result'
    when :bad_key_result
      'Bad Key Result'
    when :progressive_outcome
      og3_label_clear
    else
      goal.goal_type.humanize
    end
  end
  
  def goal_category_badge_class(goal)
    case goal.goal_category
    when :vision
      'bg-info'
    when :objective
      'bg-primary'
    when :key_result
      'bg-success'
    when :bad_key_result
      'bg-danger'
    when :progressive_outcome
      'bg-success'
    else
      'bg-secondary'
    end
  end
  
  def goal_warning_class(goal)
    return 'table-danger' if goal.should_show_warning?
    ''
  end
  
  def goal_warning_message(goal)
    if goal.bad_key_result?
      "Bad Key Result: Key Results should have a due date"
    elsif goal.vision? && !goal.has_sub_goals?
      "Vision without sub-goals: Visions should have at least one related goal"
    elsif goal.objective? && !goal.has_sub_goals?
      "Objective without sub-goals: Objectives should have at least one key result"
    else
      "This goal has a problem"
    end
  end

  def goal_no_check_in_access_tooltip(goal)
    if goal.owner_type == 'CompanyTeammate'
      only_creator_owner_can_add_confidence_checks_label
    else
      no_permission_add_confidence_checks_label
    end
  end

  def bulk_goal_check_in_form?(goal:, can_check_in:, viewer_is_goal_owner:)
    return false unless goal.started_at.present?
    return false unless goal.most_likely_target_date.present? && goal.completed_at.nil?

    if goal.edit_check_in_permission_anyone_who_can_view?
      can_check_in
    else
      viewer_is_goal_owner || policy(goal).update?
    end
  end

  def bulk_goal_note_win_cta?(goal:, show_form:)
    return false if show_form
    return false unless goal.owner_type == 'CompanyTeammate'
    return false unless goal.most_likely_target_date.present? && goal.completed_at.nil?

    goal.edit_check_in_permission_only_creator_and_owner?
  end

  def no_active_goals_for_bulk_confidence_check_html(draft_goals_url:, new_goal_url:, name:)
    draft_link = link_to('start a draft goal', draft_goals_url)
    new_link = link_to('create a new goal', new_goal_url)
    "No active goals for #{h(name)}. Either #{draft_link} or #{new_link}.".html_safe
  end

  def goal_no_edit_access_tooltip(_goal)
    "Only the goal creator or owner can edit this goal."
  end

  def timeframe_tooltip_text(goal)
    lines = []
    if goal.earliest_target_date.present?
      lines << "Earliest: #{goal.earliest_target_date.strftime('%B %d, %Y')}"
    else
      lines << "Earliest: Not set"
    end
    if goal.most_likely_target_date.present?
      lines << "Most Likely: #{goal.most_likely_target_date.strftime('%B %d, %Y')}"
    else
      lines << "Most Likely: Not set"
    end
    if goal.latest_target_date.present?
      lines << "Latest: #{goal.latest_target_date.strftime('%B %d, %Y')}"
    else
      lines << "Latest: Not set"
    end
    lines.join("\n")
  end

  # For hierarchical goal index: "no due date" | "due in X" | "due X ago"
  def goal_index_due_phrase(goal)
    date = goal.calculated_target_date
    return "no due date" if date.blank?
    today = Date.current
    if date < today
      "due #{time_ago_in_words(date)} ago"
    elsif date > today
      "due in #{distance_of_time_in_words(today, date)}"
    else
      "due today"
    end
  end

  # Sentence for hierarchical goal index: <status> | <goal type> | <due phrase>. Draft gets warning color + icon. Due shows popover with earliest/most likely/latest when present.
  def goal_index_info_sentence(goal)
    status_word = goal.status.to_s.humanize
    status_span = if goal.status == :draft
      content_tag(:span, class: 'text-warning') do
        content_tag(:i, '', class: 'bi bi-exclamation-triangle me-1', 'aria-hidden': 'true') + status_word
      end
    else
      content_tag(:span, status_word, class: '')
    end
    type_span = content_tag(:span, goal_category_label(goal), class: '')
    due_phrase = goal_index_due_phrase(goal)
    due_span = if goal_index_due_phrase_has_dates?(goal)
      popover_content = timeframe_tooltip_text(goal).gsub("\n", '<br>')
      content_tag(:span, due_phrase, class: '', style: 'cursor: pointer;',
        'data-bs-toggle' => 'popover', 'data-bs-trigger' => 'hover', 'data-bs-placement' => 'top',
        'data-bs-html' => 'true', 'data-bs-content' => popover_content)
    else
      content_tag(:span, due_phrase, class: '')
    end
    safe_join([status_span, type_span, due_span], ' | ')
  end

  def goal_index_due_phrase_has_dates?(goal)
    goal.earliest_target_date.present? || goal.most_likely_target_date.present? || goal.latest_target_date.present?
  end

  # Label for the goal's primary target date (for about_me last-confidence sentence).
  # Returns "most likely", "earliest", or "latest" depending on which date calculated_target_date used.
  def goal_primary_target_date_label(goal)
    return nil if goal.blank?
    calc = goal.calculated_target_date
    return nil if calc.blank?
    if goal.most_likely_target_date == calc
      'most likely'
    elsif goal.earliest_target_date == calc
      'earliest'
    elsif goal.latest_target_date == calc
      'latest'
    else
      'most likely'
    end
  end

  def goal_privacy_rings(goal)
    case goal.privacy_level
    when 'only_creator'
      '🔘○○○'
    when 'only_creator_and_owner'
      '🔘🔘○○'
    when 'only_creator_owner_and_managers'
      '🔘🔘🔘○'
    when 'everyone_in_company'
      '🔘🔘🔘🔘'
    else
      '○○○○'
    end
  end
  
  def goal_privacy_label(goal)
    case goal.privacy_level
    when 'only_creator'
      'Creator Only'
    when 'only_creator_and_owner'
      'Creator & Owner'
    when 'only_creator_owner_and_managers'
      'Creator, Owner & Managers'
    when 'everyone_in_company'
      'Everyone in Company'
    else
      goal.privacy_level.humanize
    end
  end
  
  def goal_privacy_rings_with_label(goal)
    "#{goal_privacy_rings(goal)} #{goal_privacy_label(goal)}"
  end

  # Standardized visibility display: "Visible to: 🔘🔘🔘○" with tooltip
  # Use this for dense/moderate density views (tables, lists, cards)
  def goal_visibility_display(goal)
    "Visible to: #{goal_privacy_rings(goal)}"
  end
  
  def goal_privacy_tooltip_text(goal)
    case goal.privacy_level
    when 'only_creator'
      'Only the creator can view this goal'
    when 'only_creator_and_owner'
      'The creator and owner can view this goal'
    when 'only_creator_owner_and_managers'
      'The creator, owner, and their managers can view this goal'
    when 'everyone_in_company'
      'Everyone in the company can view this goal'
    else
      goal.privacy_level.humanize
    end
  end

  def goal_privacy_badge_class(goal)
    case goal.privacy_level
    when 'only_creator'
      'bg-dark'
    when 'only_creator_and_owner'
      'bg-danger'
    when 'only_creator_owner_and_managers'
      'bg-warning text-dark'
    when 'everyone_in_company'
      'bg-light text-dark border'
    else
      'bg-secondary'
    end
  end

  def goal_privacy_icon(goal)
    case goal.privacy_level
    when 'only_creator'
      'bi-lock-fill'
    when 'only_creator_and_owner'
      'bi-person-lock'
    when 'only_creator_owner_and_managers'
      'bi-people'
    when 'everyone_in_company'
      'bi-globe'
    else
      'bi-shield'
    end
  end
  
  def prepare_visualization_data(goals)
    goal_ids = goals.pluck(:id)
    
    # Load goals with associations
    goals_with_associations = goals.includes(:outgoing_links, :incoming_links, :owner, :creator, :company)
    
    # Get all links involving these goals (both directions)
    links = GoalLink.where(parent_id: goal_ids)
                    .or(GoalLink.where(child_id: goal_ids))
                    .includes(:parent, :child)
    
    # Build category map
    categories = goals_with_associations.map { |g| [g.id, g.goal_category] }.to_h
    
    {
      goals: goals_with_associations,
      links: links,
      categories: categories
    }
  end
  
  def render_tree_node(goal, depth, parent_child_map, categories, organization, check_ins_by_goal: {})
    children = parent_child_map[goal.id] || []
    category = categories[goal.id]
    badge_class = case category
    when :vision
      'bg-info'
    when :objective
      'bg-primary'
    when :key_result
      'bg-success'
    when :bad_key_result
      'bg-danger'
    else
      'bg-secondary'
    end
    check_in = check_ins_by_goal[goal.id]
    soft = goal_soft_status(goal, organization: organization, check_in: check_in, include_empty: false)
    
    html = content_tag(:div, class: 'tree-node', style: "margin-left: #{depth * 40}px; margin-bottom: 10px;") do
      content_tag(:div, class: 'd-flex align-items-center') do
        arrow = depth > 0 ? content_tag(:i, '', class: 'bi bi-arrow-return-right me-2', style: 'color: #999;') : ''.html_safe
        card_content = content_tag(:div, class: 'card', style: 'min-width: 300px; max-width: 500px;') do
          content_tag(:div, class: 'card-body p-2') do
            content_tag(:div, class: 'd-flex align-items-center justify-content-between') do
              left = content_tag(:div, class: 'flex-grow-1') do
                title_row = safe_join([
                  link_to(goal.title, organization_goal_path(organization, goal), class: 'text-decoration-none fw-bold'),
                  soft_status_chip_html(soft)
                ])
                safe_join([
                  title_row,
                  tag(:br),
                  content_tag(:span, goal_category_label(goal), class: "badge #{badge_class}", style: 'font-size: 0.7em;')
                ])
              end
              right = children.any? ? content_tag(:span, pluralize(children.count, 'child'), class: 'badge bg-light text-dark') : ''.html_safe
              safe_join([left, right])
            end
          end
        end
        safe_join([arrow, card_content])
      end
    end
    
    children_html = children.map do |child|
      render_tree_node(child, depth + 1, parent_child_map, categories, organization, check_ins_by_goal: check_ins_by_goal)
    end
    
    safe_join([html] + children_html)
  end

  def soft_status_chip_html(soft)
    return "".html_safe if soft.blank?

    link_to soft[:path], class: "text-decoration-none", title: "Open goal (#{soft[:label]})" do
      content_tag(:span, soft[:label], class: "badge rounded-pill #{soft[:class]}", style: soft[:style])
    end
  end
  
  def render_nested_goal(goal, depth, parent_child_map, categories, organization)
    children = parent_child_map[goal.id] || []
    category = categories[goal.id]
    badge_class = case category
    when :vision
      'bg-info'
    when :objective
      'bg-primary'
    when :key_result
      'bg-success'
    when :bad_key_result
      'bg-danger'
    else
      'bg-secondary'
    end
    
    border_color = case category
    when :vision
      '#17a2b8'
    when :objective
      '#007bff'
    when :key_result
      '#28a745'
    when :bad_key_result
      '#dc3545'
    else
      '#6c757d'
    end
    
    html = content_tag(:div, class: 'nested-goal-card', style: "margin-left: #{depth * 30}px; margin-bottom: 15px; border-left: 4px solid #{border_color};") do
      card = content_tag(:div, class: 'card', style: "background: #{depth == 0 ? '#fff' : '#f8f9fa'};") do
        content_tag(:div, class: 'card-body') do
          content_tag(:div, class: 'd-flex align-items-center justify-content-between') do
            left = content_tag(:div, class: 'flex-grow-1') do
              link_to(goal.title, organization_goal_path(organization, goal), class: 'text-decoration-none fw-bold') +
              tag(:br) +
              content_tag(:span, goal_category_label(goal), class: "badge #{badge_class}", style: 'font-size: 0.7em; margin-top: 5px;')
            end
            right = children.any? ? content_tag(:span, pluralize(children.count, 'child'), class: 'badge bg-light text-dark') : ''
            left + right
          end
        end
      end
      
      children_html = if children.any?
        content_tag(:div, class: 'nested-children', style: 'margin-top: 10px;') do
          children.map { |child| render_nested_goal(child, depth + 1, parent_child_map, categories, organization) }.join.html_safe
        end
      else
        ''
      end
      
      card + children_html
    end
    
    html
  end
  
  # Select value for "hit late" terminal option; maps to 100 via Integer/String#to_i.
  CONFIDENCE_TERMINAL_HIT_LATE = "100_late"
  # OG3: hit current aim and create the next Progressive Outcome aim.
  CONFIDENCE_TERMINAL_HIT_ADVANCE = "100_advance"
  CONFIDENCE_TERMINAL_HIT_LATE_ADVANCE = "100_late_advance"

  def confidence_percentage_options(goal: nil)
    options = []
    # 0% done sits at the top next to the low active band; 100% done options stay at the end.
    options << [confidence_missed_option_label, 0]
    (5..95).step(5).each do |percent|
      options << [confidence_active_option_label(percent), percent]
    end
    options << [confidence_hit_on_time_option_label, 100]
    options << [confidence_hit_late_option_label, CONFIDENCE_TERMINAL_HIT_LATE]

    if goal&.progressive_outcome? && goal.progressive_next_aim.present?
      next_aim = goal.progressive_next_aim.humanize
      options << [confidence_hit_and_advance_on_time_option_label(next_aim), CONFIDENCE_TERMINAL_HIT_ADVANCE]
      options << [confidence_hit_and_advance_late_option_label(next_aim), CONFIDENCE_TERMINAL_HIT_LATE_ADVANCE]
    end

    options
  end

  def confidence_active_option_label(percent)
    "I'm #{percent}% confident it will be hit by that date"
  end

  def confidence_missed_option_label
    "I'm calling this done (0%) and even though it was missed... The most important part is that I'll put Learnings below"
  end

  def confidence_hit_on_time_option_label
    "I'm calling this done (100%) and it was hit 🎉 and on time 🎊... The most important part is that I'll put Learnings below"
  end

  def confidence_hit_late_option_label
    "I'm calling this done (100%) and it was hit 🎉, though it took longer than originally thought... The most important part is that I'll put Learnings below"
  end

  def confidence_hit_and_advance_on_time_option_label(next_aim)
    "I'm calling this done (100%) and it was hit 🎉 on time... And advance the OG3 ladder to #{next_aim}. Learnings below still matter most."
  end

  def confidence_hit_and_advance_late_option_label(next_aim)
    "I'm calling this done (100%) and it was hit 🎉 late... And advance the OG3 ladder to #{next_aim}. Learnings below still matter most."
  end

  def confidence_advance_requested?(confidence_param)
    confidence_param.to_s.include?("advance")
  end

  # Selected option value for a check-in (distinguishes the two 100% labels via date inference).
  def selected_confidence_percentage_option(goal, check_in)
    return nil unless check_in&.confidence_percentage

    pct = check_in.confidence_percentage
    return pct unless pct == 0 || pct == 100
    return 0 if pct == 0

    goal_inferred_hit_late?(goal) ? CONFIDENCE_TERMINAL_HIT_LATE : 100
  end

  def goal_inferred_hit_late?(goal)
    return false unless goal.most_likely_target_date.present?

    completed_date = goal.completed_at&.to_date || Date.current
    completed_date > goal.most_likely_target_date
  end

  def confidence_reason_placeholder
    "Brief update or Learnings (encouraged when completing)..."
  end
  
  def current_week_start
    Date.current.beginning_of_week(:monday)
  end
  
  def current_week_range
    start = current_week_start
    finish = start.end_of_week(:sunday)
    "#{start.strftime('%a, %b %d')} - #{finish.strftime('%a, %b %d, %Y')}"
  end
  
  def goal_check_in_tooltip_content(check_in)
    lines = []
    lines << "<strong>Week:</strong> #{check_in.week_display}"
    lines << "<strong>Confidence:</strong> #{check_in.confidence_percentage}%"
    if check_in.confidence_reason.present?
      lines << "<strong>Reason:</strong> #{check_in.confidence_reason}"
    end
    lines << "<strong>Reported by:</strong> #{check_in.confidence_reporter.display_name}"
    lines.join('<br>')
  end
  
  def goal_current_view_name(current_mode = nil)
    # If current_mode is not provided, fall back to action_name for backward compatibility
    mode = current_mode || (action_name == 'show' ? :view : (action_name == 'edit' ? :edit : (action_name == 'weekly_update' ? :check_in : :view)))
    
    case mode
    when :view
      'View Mode'
    when :edit
      'Edit Mode'
    when :check_in
      confidence_check_mode_label
    else
      'View Mode' # Default
    end
  end
  
  def sort_goals_for_display(goals, sort: nil, direction: nil)
    Goals::CollectionSorter.call(
      goals,
      sort: sort || @goal_child_sort || @current_filters&.dig(:sort) || 'most_likely_target_date',
      direction: direction || @goal_child_sort_direction || @current_filters&.dig(:direction)
    )
  end

  def render_hierarchical_indented_goal(goal, depth, parent_child_map, organization, most_recent_check_ins_by_goal = {})
    children = (parent_child_map[goal.id] || []).compact
    indent_px = depth * 30
    warning_class = goal_warning_class(goal)
    border_style = depth > 0 ? 'border-left: 2px solid #dee2e6; padding-left: 15px;' : ''
    most_recent_check_in = most_recent_check_ins_by_goal[goal.id]
    
    html = content_tag(:div, class: "list-group-item #{warning_class}", style: "margin-left: #{indent_px}px; #{border_style}") do
      content_tag(:div, class: 'd-flex w-100 justify-content-between align-items-start') do
        flex_grow = content_tag(:div, class: 'flex-grow-1') do
          title = content_tag(:h5, class: 'mb-1') do
            link_to(goal.title, organization_goal_path(organization, goal), class: 'text-decoration-none') +
            content_tag(:span, goal_category_label(goal), class: "badge ms-2 #{goal_category_badge_class(goal)}") +
            (goal.should_show_warning? ? content_tag(:i, '', class: 'bi bi-exclamation-triangle text-warning ms-1', 'data-bs-toggle': 'tooltip', 'data-bs-title': goal_warning_message(goal)) : '')
          end
          badges = content_tag(:p, class: 'mb-1') do
            owned_by_span = content_tag(:span, " | Owned by: #{goal_owner_display_name(goal)}", class: 'text-muted small ms-2')
            external_links = goal_external_association_links(organization, goal)
            content_tag(:span, goal.timeframe.to_s.humanize, class: "badge me-2 #{timeframe_badge_class(goal.timeframe)}", 'data-bs-toggle': 'tooltip', 'data-bs-title': timeframe_tooltip_text(goal)) +
            content_tag(:span, goal.status.to_s.humanize, class: "badge me-2 #{status_badge_class(goal.status)}") +
            content_tag(:span, goal_visibility_display(goal), class: 'text-muted small ms-2', 'data-bs-toggle': 'tooltip', 'data-bs-title': goal_privacy_tooltip_text(goal)) +
            owned_by_span + external_links
          end
          check_in_sentence = ''
          if most_recent_check_in.present?
            check_in_sentence = content_tag(:p, class: 'mb-1 small text-muted') do
              render 'organizations/goals/goal_check_in_sentence', check_in: most_recent_check_in, goal: goal
            end
          end
          title + badges + check_in_sentence
        end
        actions = content_tag(:div, class: 'ms-3') do
          start_button = ''.html_safe
          if goal.started_at.nil? && policy(goal)&.update?
            start_button = button_to(start_organization_goal_path(organization, goal), method: :patch, class: 'btn btn-primary btn-sm me-2', form: { style: 'display: inline-block;' }) do
              content_tag(:i, '', class: 'bi bi-play-circle me-1') + 'Start'.html_safe
            end
          end
          view_button = link_to(organization_goal_path(organization, goal), class: 'btn btn-outline-primary btn-sm') do
            content_tag(:i, '', class: 'bi bi-eye')
          end
          start_button + view_button
        end
        flex_grow + actions
      end
    end
    
    children_html = children.map { |child| render_hierarchical_indented_goal(child, depth + 1, parent_child_map, organization, most_recent_check_ins_by_goal) }.join.html_safe
    
    (html + children_html).html_safe
  end
  
  
  def calculate_goals_overview_stats(goals)
    stats = {
      visions_now: 0,
      visions_not_started: 0,
      objectives_now: 0,
      objectives_next: 0,
      objectives_later: 0,
      objectives_not_started: 0,
      outcomes_now: 0,
      outcomes_next: 0,
      outcomes_later: 0,
      outcomes_not_started: 0,
      progressive_now: 0,
      progressive_next: 0,
      progressive_later: 0,
      progressive_not_started: 0,
      stepping_stones_now: 0,
      stepping_stones_next: 0,
      stepping_stones_later: 0,
      stepping_stones_not_started: 0
    }

    goals.each do |goal|
      # Visions: inspirational_objective with no due date
      if goal.goal_type == 'inspirational_objective' && goal.most_likely_target_date.nil?
        if goal.started_at.present?
          stats[:visions_now] += 1
        else
          stats[:visions_not_started] += 1
        end
      # Objectives: inspirational_objective with due date
      elsif goal.goal_type == 'inspirational_objective' && goal.most_likely_target_date.present?
        bump_overview_timeframe_stats!(stats, goal, prefix: :objectives)
      # Outcomes: qualitative or quantitative key results
      elsif goal.goal_type.in?(%w[qualitative_key_result quantitative_key_result])
        bump_overview_timeframe_stats!(stats, goal, prefix: :outcomes)
      # Progressive outcomes
      elsif goal.goal_type == 'progressive_outcome'
        bump_overview_timeframe_stats!(stats, goal, prefix: :progressive)
      # Stepping Stones: stepping_stone_activity
      elsif goal.goal_type == 'stepping_stone_activity'
        bump_overview_timeframe_stats!(stats, goal, prefix: :stepping_stones)
      end
    end

    stats
  end

  def bump_overview_timeframe_stats!(stats, goal, prefix:)
    if goal.started_at.nil? || goal.most_likely_target_date.nil?
      stats[:"#{prefix}_not_started"] += 1
      return
    end

    case goal.timeframe
    when :now then stats[:"#{prefix}_now"] += 1
    when :next then stats[:"#{prefix}_next"] += 1
    when :later then stats[:"#{prefix}_later"] += 1
    end
  end

  def goals_overview_cell_path(organization, filters:, goal_types:, timeframe: nil, status: nil)
    overrides = {
      spotlight: "goals_overview",
      goal_type: Array(goal_types)
    }
    overrides[:timeframe] = timeframe if timeframe.present?
    overrides[:status] = Array(status) if status.present?
    goal_index_path_with_footer_params(organization, filters: filters, **overrides)
  end

  def goals_overview_cell(count, path:)
    return content_tag(:span, "—", class: "text-muted") if count.nil?
    return content_tag(:span, count) if count.to_i.zero? || path.blank?

    link_to(count, path, class: "text-decoration-none fw-semibold")
  end

  # Presentation for Top priority / Recently added / Overdue spotlights.
  # Summarizes a subset of the current filtered list — never narrows @goals.
  def goal_filter_spotlight_presentation(spotlight, goals)
    list = goals.respond_to?(:to_a) ? goals.to_a : Array(goals)
    case spotlight.to_s
    when "top_priority"
      subset = list.select { |g| g.became_top_priority.present? }
      top = subset.sort_by { |g| g.became_top_priority || Time.at(0) }.reverse.first(2)
      {
        headline: "Top priority",
        count: subset.size,
        stats: [
          ["Flagged", subset.size],
          ["Active", subset.count { |g| goal_active?(g) }],
          ["Draft", subset.count { |g| g.started_at.nil? }]
        ],
        top_goals: top,
        empty_message: "No top-priority goals in this filter."
      }
    when "recently_added"
      subset = list.select { |g| g.created_at.present? && g.created_at >= 7.days.ago }
      top = subset.sort_by { |g| g.created_at || Time.at(0) }.reverse.first(2)
      {
        headline: "Recently added",
        count: subset.size,
        stats: [
          ["Last 7 days", subset.size],
          ["Active", subset.count { |g| goal_active?(g) }],
          ["Draft", subset.count { |g| g.started_at.nil? }]
        ],
        top_goals: top,
        empty_message: "No goals added in the last 7 days."
      }
    when "overdue"
      subset = list.select do |g|
        goal_active?(g) && g.most_likely_target_date.present? && g.most_likely_target_date < Date.today
      end
      top = subset.sort_by { |g| g.most_likely_target_date || Date.today }.first(2)
      days_late = subset.filter_map do |g|
        next unless g.most_likely_target_date

        (Date.today - g.most_likely_target_date).to_i
      end
      avg_days = days_late.any? ? (days_late.sum.to_f / days_late.size).round : nil
      worst = days_late.max
      {
        headline: "Overdue",
        count: subset.size,
        stats: [
          ["Past due", subset.size],
          ["Avg days late", avg_days || "—"],
          ["Worst", worst ? "#{worst}d" : "—"]
        ],
        top_goals: top,
        empty_message: "No overdue active goals in this filter."
      }
    else
      {
        headline: spotlight.to_s.humanize,
        count: list.size,
        stats: [["Goals", list.size]],
        top_goals: list.first(2),
        empty_message: "No goals found."
      }
    end
  end
  
  def goal_owner_display_name(goal)
    return 'Unknown' unless goal.owner

    if goal.owner_type == 'CompanyTeammate'
      goal.owner.person&.display_name || 'Unknown'
    elsif goal.owner_type.in?(['Company', 'Department', 'Team', 'Organization'])
      goal.owner.display_name || goal.owner.name || 'Unknown'
    else
      'Unknown'
    end
  end

  # Goals index — "Add goals for …" uses teammate initials when owner param is CompanyTeammate_*.
  def goals_index_add_goals_button_initials_for(owner_param)
    m = owner_param.to_s.match(/\ACompanyTeammate_(\d+)\z/)
    return nil unless m

    teammate = CompanyTeammate.includes(:person).find_by(id: m[1])
    person = teammate&.person
    return nil unless person

    person.max_two_initials.presence || person.email.to_s.first.to_s.upcase || '?'
  end

  # Owner param for new/bulk goal links — use URL filter when present (even if teammate is not in switcher list).
  def goals_index_add_goal_owner_value(goal_special_owner_filter:, filter_owner_is_entity:, filter_owner_param:, selected_filter_is_owner:, selected_owner_value:, fallback_owner_value:)
    return fallback_owner_value if goal_special_owner_filter
    return filter_owner_param if filter_owner_is_entity
    return selected_owner_value if selected_filter_is_owner && selected_owner_value.present?

    fallback_owner_value
  end

  # Fallback text when initials are not shown (non-teammate owners).
  def goals_index_add_goal_owner_label(selected_owner_label:, filter_owner_param:, current_person:)
    if selected_owner_label.present?
      selected_owner_label.to_s.sub(/\A(?:Teammate|Company|Department|Team):\s*/, '')
    elsif (m = filter_owner_param.to_s.match(/\ACompanyTeammate_(\d+)\z/))
      teammate = CompanyTeammate.includes(:person).find_by(id: m[1])
      teammate&.person&.casual_name.presence || teammate&.person&.display_name.presence || 'myself'
    else
      current_person&.display_name.presence || 'myself'
    end
  end

  # Hierarchical-collapsible goals tree (see Goal#show_quick_note_cta_in_hierarchical_tree?).
  def show_hierarchical_collapsible_goal_quick_note_cta?(goal)
    goal.show_quick_note_cta_in_hierarchical_tree?(current_company_teammate)
  end

  # Returns a short phrase when the goal is associated to one or more prompts (e.g. "In reflection: Weekly Check-in"), or nil.
  def goal_prompt_association_display(goal)
    return nil if goal.prompt_goals.blank?

    titles = goal.prompt_goals.map { |pg| pg.prompt.prompt_template.title }.uniq
    return nil if titles.empty?

    reflection_label = company_label_for('reflection', 'Reflection')
    "In #{reflection_label.downcase}: #{titles.join(', ')}"
  end

  # Path to remove a PromptGoal or polymorphic GoalAssociation from the goal side or associable page.
  def goal_external_association_destroy_path(organization, association_record, return_url: nil, for_company_teammate_id: nil)
    case association_record
    when PromptGoal
      organization_prompt_prompt_goal_path(organization, association_record.prompt, association_record)
    when GoalAssociation
      extra = { return_url: return_url, for_company_teammate_id: for_company_teammate_id }.compact
      associable_goal_association_path(organization, association_record.associable, association_record, **extra)
    else
      raise ArgumentError, "Unsupported association record: #{association_record.class.name}"
    end
  end

  # Plain-text summary of non-prompt goal links (assignments, abilities, aspirations) for compact UI.
  def goal_non_prompt_associations_summary(goal)
    return nil if goal.goal_associations.blank?

    parts = []
    goal.goal_associations.includes(:associable).each do |ga|
      next unless ga.associable

      label = case ga.associable
              when Assignment
                "Assignment: #{ga.associable.title}"
              when Ability
                "Ability: #{ga.associable.name}"
              when Aspiration
                "Aspiration: #{ga.associable.name}"
              else
                ga.associable_type
              end
      parts << label
    end
    return nil if parts.empty?

    parts.uniq.join(' · ')
  end

  # Renders links for prompts + polymorphic associables next to goal title (index views).
  def goal_external_association_links(organization, goal)
    safe_join(
      goal_external_association_link_items(organization, goal).compact,
      tag.span(' ', class: 'text-muted')
    )
  end

  def goal_external_association_link_items(organization, goal)
    items = []
    if goal.association(:prompt_goals).loaded? ? goal.prompt_goals.any? : goal.prompt_goals.exists?
      pg = goal.prompt_goals.min_by(&:id)
      items << link_to(
        "| #{goal_prompt_association_display(goal)}",
        edit_organization_prompt_path(organization, pg.prompt),
        target: '_blank',
        rel: 'noopener',
        class: 'text-muted small text-decoration-none'
      )
    end

    associations = if goal.association(:goal_associations).loaded?
                     goal.goal_associations
                   else
                     goal.goal_associations.includes(:associable)
                   end

    associations.each do |ga|
      next unless ga.associable

      path = case ga.associable
             when Assignment
               organization_assignment_path(organization, ga.associable)
             when Ability
               organization_ability_path(organization, ga.associable)
             when Aspiration
               organization_aspiration_path(organization, ga.associable)
             else
               next
             end
      text = case ga.associable
             when Assignment
               "| Assignment: #{ga.associable.title}"
             when Ability
               "| Ability: #{ga.associable.name}"
             when Aspiration
               "| Aspiration: #{ga.associable.name}"
             end
      items << link_to(text, path, class: 'text-muted small text-decoration-none')
    end
    items
  end
  
  # Returns the owner's profile image or organization initials, wrapped with a tooltip showing the full owner name
  # For CompanyTeammate owners: shows their profile image or initials
  # For Organization owners: shows organization initials
  def goal_owner_image(goal, size: 48)
    inner = goal_owner_image_content(goal, size: size)
    tooltip_title = goal_owner_display_name(goal)
    content_tag :span,
                inner,
                'data-bs-toggle': 'tooltip',
                'data-bs-title': tooltip_title,
                title: tooltip_title
  end

  # Inner content for goal owner image (avatar or initials). Use goal_owner_image for the version with tooltip.
  def goal_owner_image_content(goal, size: 48)
    return organization_initials_circle('?', size: size) unless goal.owner

    if goal.owner_type == 'CompanyTeammate'
      teammate_profile_image(goal.owner, size: size)
    elsif goal.owner_type.in?(%w[Company Department Team Organization])
      group_avatar(goal.owner, size: size)
    else
      organization_initials_circle('?', size: size)
    end
  end

  def goal_is_completed?(goal)
    goal.completed_at.present?
  end

  def goal_active?(goal)
    goal.started_at.present? && goal.completed_at.blank? && goal.deleted_at.blank?
  end

  # Most recent check-in for the completed-goal banner (reporter, outcome, learnings).
  def goal_completion_banner_check_in(goal)
    return nil unless goal_is_completed?(goal)

    goal.goal_check_ins.includes(:confidence_reporter).recent.first
  end

  def goal_completion_banner_emphasis(text)
    content_tag(:span, text, class: "goal-completion-banner__emphasis")
  end

  def goal_completion_banner_join_phrases(phrases)
    return nil if phrases.blank?

    case phrases.length
    when 1
      phrases.first
    when 2
      safe_join([phrases[0], " and ", phrases[1]])
    else
      safe_join([safe_join(phrases[0..-2], ", "), ", and ", phrases.last])
    end
  end

  def goal_completion_banner_target_dates_phrase(goal)
    clauses = []
    if goal.earliest_target_date.present?
      clauses << safe_join(["the earliest ", goal_completion_banner_emphasis(format_date_in_user_timezone(goal.earliest_target_date))])
    end
    if goal.latest_target_date.present?
      clauses << safe_join(["the latest ", goal_completion_banner_emphasis(format_date_in_user_timezone(goal.latest_target_date))])
    end
    if goal.most_likely_target_date.present?
      clauses << safe_join(["most likely on ", goal_completion_banner_emphasis(format_date_in_user_timezone(goal.most_likely_target_date))])
    end

    goal_completion_banner_join_phrases(clauses)
  end

  def goal_completion_banner_opening_paragraph(goal)
    start_at = goal.started_at || goal.created_at
    start_label = format_date_in_user_timezone(start_at)
    owner_name = goal_owner_display_name(goal)
    title = goal.title

    paragraph = safe_join([
      "On ",
      goal_completion_banner_emphasis(start_label),
      ", ",
      goal_completion_banner_emphasis(owner_name),
      " set out to ",
      goal_completion_banner_emphasis(title),
      "."
    ])

    target_dates = goal_completion_banner_target_dates_phrase(goal)
    if target_dates.present?
      paragraph = safe_join([paragraph, " They said they'd have this done by ", target_dates, "."])
    end

    if goal.initial_confidence.present?
      confidence_label = goal.initial_confidence.to_s.humanize
      paragraph = safe_join([
        paragraph,
        " This was a ",
        goal_completion_banner_emphasis(confidence_label),
        " confidence-level goal."
      ])
    end

    paragraph
  end

  def goal_completion_banner_reporter_casual_name(reporter)
    return "Someone" unless reporter

    reporter.casual_name.presence || reporter.display_name
  end

  def goal_completion_banner_outcome_label(check_in)
    case check_in&.confidence_percentage
    when 100
      "hit!"
    when 0
      "missed"
    else
      "#{check_in&.confidence_percentage}%"
    end
  end

  def goal_completion_banner_completion_paragraph(goal, check_in)
    completed_label = format_time_in_user_timezone(goal.completed_at)
    reporter_name = goal_completion_banner_reporter_casual_name(check_in&.confidence_reporter)
    outcome = goal_completion_banner_outcome_label(check_in)

    safe_join([
      "On ",
      goal_completion_banner_emphasis(completed_label),
      ", ",
      goal_completion_banner_emphasis(reporter_name),
      " marked this goal as ",
      goal_completion_banner_emphasis(outcome)
    ]) + "."
  end

  def goal_completion_banner_learnings_text(check_in)
    check_in&.confidence_reason.to_s.strip.presence
  end

  def goal_completion_banner_learnings_paragraph(check_in)
    learnings = goal_completion_banner_learnings_text(check_in)
    if learnings.present?
      safe_join([
        "Here is what they learned: ",
        content_tag(:span, learnings, class: "goal-completion-banner__emphasis goal-completion-banner__learnings")
      ])
    else
      content_tag(:span, "No learnings text was saved on the completion record.", class: "text-muted fst-italic")
    end
  end

  def goal_teammate_casual_name(teammate)
    return nil unless teammate&.person

    teammate.person.casual_name.presence || teammate.person.display_name
  end

  # Resolves last editor teammate for linking; uses PaperTrail meta (+current_teammate_id+) when present.
  def goal_last_updater_teammate(goal)
    v = goal_last_update_version(goal)
    teammate = goal_updater_teammate_from_version(v)
    return teammate if teammate

    if v.nil? && (goal.updated_at - goal.created_at).abs < 2.seconds
      goal.creator
    end
  end

  def goal_last_update_version(goal)
    PaperTrail::Version
      .where(item_type: 'Goal', item_id: goal.id)
      .where.not(event: 'create')
      .order(created_at: :desc)
      .first
  end

  def goal_updater_teammate_from_version(version)
    return nil if version.blank?

    if version.respond_to?(:current_teammate_id) && version.current_teammate_id.present?
      CompanyTeammate.find_by(id: version.current_teammate_id)
    elsif version.whodunnit.present?
      CompanyTeammate.find_by(id: version.whodunnit)
    end
  end

  # PaperTrail actor + timestamps for goal history footer.
  def goal_audit_created_meta(goal)
    first_version = goal.versions.reorder(created_at: :asc, id: :asc).first
    [paper_trail_whodunnit_casual_name(first_version), goal.created_at]
  end

  def goal_audit_last_updated_meta(goal)
    last_update = goal.versions.where(event: 'update').reorder(created_at: :desc, id: :desc).first
    if last_update
      [paper_trail_whodunnit_casual_name(last_update), last_update.created_at]
    else
      first_version = goal.versions.reorder(created_at: :asc, id: :asc).first
      [paper_trail_whodunnit_casual_name(first_version), goal.updated_at]
    end
  end

  def goal_creator_and_last_updated_phrase(goal, organization)
    creator = goal.creator
    creator_label = goal_teammate_casual_name(creator)
    creator_path = goal_teammate_path(organization, creator)
    created_part = format_time_in_user_timezone(goal.created_at)

    creator_html =
      if creator_path.present?
        link_to creator_label, creator_path, class: 'text-decoration-none'
      else
        creator_label
      end

    updater = goal_last_updater_teammate(goal)
    last_version = goal_last_update_version(goal)
    updated_part = format_time_in_user_timezone(goal.updated_at)

    if updater || last_version.present?
      updater_label = if last_version.present?
        paper_trail_whodunnit_casual_name(last_version)
      else
        goal_teammate_casual_name(updater)
      end
      updater_path = updater.present? ? goal_teammate_path(organization, updater) : nil
      impersonating = last_version.respond_to?(:impersonating_teammate_id) && last_version.impersonating_teammate_id.present?
      link_ok = updater_path.present? && (last_version.blank? || !impersonating)
      updater_html =
        if link_ok
          link_to updater_label, updater_path, class: 'text-decoration-none'
        else
          updater_label
        end
      safe_join(
        [
          creator_html,
          " created on #{created_part}, and ",
          updater_html,
          " last updated on #{updated_part}."
        ],
        ''
      )
    else
      safe_join(
        [
          creator_html,
          " created on #{created_part}, and last updated on #{updated_part}."
        ],
        ''
      )
    end
  end

  def goal_last_check_in_recency_phrase(goal)
    last = goal.goal_check_ins.recent.first
    return goal_has_no_confidence_checks_label if last.blank?

    last_confidence_check_ago_label(time: time_ago_in_words(last.created_at))
  end

  def goal_owner_path(organization, goal)
    owner = goal.owner
    return nil unless owner

    case owner
    when CompanyTeammate
      about_me_organization_company_teammate_path(organization, owner)
    when Department
      organization_department_path(organization, owner)
    when Team
      organization_team_path(organization, owner)
    when Organization
      organization_path(owner)
    end
  end

  # Goal show breadcrumbs: for teammate-owned goals, Grow by Goals → filtered Goals index → title.
  def goal_show_breadcrumb_crumbs(organization, goal)
    owner_type = goal.owner_type == "Organization" ? "Company" : goal.owner_type
    owner_filter = owner_type.present? && goal.owner_id.present? ? "#{owner_type}_#{goal.owner_id}" : nil
    goals_index_url =
      if owner_filter.present?
        organization_goals_path(organization, owner_id: owner_filter)
      else
        organization_goals_path(organization)
      end

    crumbs = []
    if goal.owner.is_a?(CompanyTeammate)
      casual = goal_teammate_casual_name(goal.owner)
      if casual.present?
        crumbs << {
          label: "#{casual} Grow by Goals",
          url: my_growth_goals_organization_company_teammate_path(organization, goal.owner)
        }
        crumbs << { label: "#{casual} Goals", url: goals_index_url }
      else
        crumbs << { label: "#{goal_owner_display_name(goal)} Goals", url: goals_index_url }
      end
    else
      crumbs << { label: "#{goal_owner_display_name(goal)} Goals", url: goals_index_url }
    end
    crumbs << { label: goal.title, url: nil }
    crumbs
  end

  def goal_teammate_path(organization, teammate)
    return nil unless teammate

    about_me_organization_company_teammate_path(organization, teammate)
  end
  
  def goal_completion_outcome(goal)
    return nil unless goal_is_completed?(goal)
    
    last_check_in = goal.goal_check_ins.recent.first
    return nil unless last_check_in
    
    if last_check_in.confidence_percentage == 100
      # Check if completed late
      if goal.most_likely_target_date.present? && goal.completed_at.to_date > goal.most_likely_target_date
        :hit_late
      else
        :hit
      end
    elsif last_check_in.confidence_percentage == 0
      :miss
    else
      nil
    end
  end
  
  def goal_status_icon(goal)
    return 'bi-tools' unless goal_is_completed?(goal)
    
    last_check_in = goal.goal_check_ins.recent.first
    return 'bi-tools' unless last_check_in
    
    if last_check_in.confidence_percentage == 100
      'bi-check-circle'
    elsif last_check_in.confidence_percentage == 0
      'bi-x-circle'
    else
      'bi-tools'
    end
  end
  
  def goal_should_be_struck_through?(goal)
    return false unless goal_is_completed?(goal)
    
    last_check_in = goal.goal_check_ins.recent.first
    return false unless last_check_in
    
    last_check_in.confidence_percentage == 100
  end
  
  def goal_completion_badge_text(goal)
    outcome = goal_completion_outcome(goal)
    return nil unless outcome
    
    case outcome
    when :hit
      'Hit'
    when :hit_late
      'Hit (Late)'
    when :miss
      'Missed'
    else
      nil
    end
  end
  
  def child_goal_action_button(goal)
    if goal.needs_target_date?
      { type: 'fix', text: 'Fix Goal', class: 'btn-danger' }
    elsif goal.needs_start?
      { type: 'start', text: 'Start', class: 'btn-primary' }
    else
      nil
    end
  end

  # Options for the reusable on-track / off-track pill. Returns nil when status is :na.
  # status: :good_green (dark green), :green (light green), :yellow, :red
  def on_track_pill_options(status)
    return nil if status.blank? || status == :na

    label =
      case status
      when :red then "Off Track"
      when :yellow then "Barely On-Track"
      when :stale then "Stale"
      else "On Track"
      end
    case status
    when :good_green
      { label: label, style: 'background-color: #198754;', class: 'ms-1' }
    when :green
      { label: label, style: 'background-color: #a3cfbb; color: #0f5132;', class: 'ms-1' }
    when :yellow
      { label: label, style: nil, class: 'bg-warning text-dark ms-1' }
    when :red
      { label: label, style: nil, class: 'bg-danger ms-1' }
    when :stale
      { label: label, style: nil, class: 'bg-danger ms-1' }
    else
      nil
    end
  end

  # Soft status for Prize viz chips (show + click). Prefer passing +check_in+ to avoid N+1.
  # Returns nil when there is nothing useful to show (unless include_empty: true).
  def goal_soft_status(goal, organization:, check_in: nil, include_empty: false)
    show_path = organization_goal_path(organization, goal)
    check_in_path = organization_goal_path(organization, goal, anchor: "check-in")

    if goal_is_completed?(goal)
      outcome = soft_status_completion_outcome(goal, check_in)
      label =
        case outcome
        when :hit then "Hit"
        when :hit_late then "Hit (Late)"
        when :miss then "Missed"
        else "Done"
        end
      badge_class =
        case outcome
        when :miss then "bg-danger ms-1"
        when :hit_late then "bg-warning text-dark ms-1"
        else "bg-success ms-1"
        end
      return {
        kind: :completed,
        label: label,
        class: badge_class,
        style: nil,
        path: check_in.present? ? check_in_path : show_path,
        stroke: outcome == :miss ? "#dc3545" : "#198754"
      }
    end

    if goal.started_at.nil?
      return {
        kind: :draft,
        label: "Draft",
        class: "bg-secondary ms-1",
        style: nil,
        path: show_path,
        stroke: "#6c757d"
      }
    end

    if check_in.present?
      status = goal.on_track_status_for_check_in(check_in)
      opts = on_track_pill_options(status)
      if opts.present?
        return {
          kind: :on_track,
          label: opts[:label],
          class: opts[:class],
          style: opts[:style],
          path: check_in_path,
          status: status,
          stroke: soft_status_stroke_for_on_track(status)
        }
      end
    end

    return nil unless include_empty

    {
      kind: :empty,
      label: "No check-in",
      class: "bg-light text-muted border ms-1",
      style: nil,
      path: check_in_path,
      stroke: "#adb5bd"
    }
  end

  def soft_status_completion_outcome(goal, check_in)
    ci = check_in || goal.goal_check_ins.recent.first
    return nil unless ci

    if ci.confidence_percentage == 100
      if goal.most_likely_target_date.present? && goal.completed_at.present? &&
          goal.completed_at.to_date > goal.most_likely_target_date
        :hit_late
      else
        :hit
      end
    elsif ci.confidence_percentage == 0
      :miss
    end
  end

  def soft_status_stroke_for_on_track(status)
    case status
    when :good_green then "#198754"
    when :green then "#a3cfbb"
    when :yellow then "#ffc107"
    when :red, :stale then "#dc3545"
    else "#adb5bd"
    end
  end

  GOAL_INDEX_CONFIDENCE_HIERARCHY_VIEWS = %w[
    confidence_hierarchy
    quick_view
  ].freeze

  GOAL_INDEX_VIEW_STYLES = (%w[
    confidence_hierarchy
    quick_view
    spreadsheet
    hierarchical-collapsible-hidden-checks
    table cards list network tree nested timeline
    hierarchical-indented hierarchical-collapsible
  ] + Goals::HighchartsVizData::CHART_KINDS).freeze

  GOAL_INDEX_VIEW_STYLE_LABELS = {
    "table" => "Table",
    "cards" => "Cards",
    "list" => "List",
    "network" => "Network (SVG)",
    "tree" => "Tree (SVG)",
    "nested" => "Nested",
    "timeline" => "Timeline",
    "hierarchical-indented" => "Hierarchical indented",
    "hierarchical-collapsible" => "Hierarchical collapsible (with checks)",
    "hierarchical-collapsible-hidden-checks" => "Hierarchical collapsible (hidden checks)",
    "confidence_hierarchy" => "Confidence hierarchy",
    "quick_view" => "Quick View",
    "spreadsheet" => "Spreadsheet",
    "hc-networkgraph" => "HC Network graph",
    "hc-treegraph" => "HC Treegraph",
    "hc-treegraph-boxes" => "HC Treegraph (boxes)",
    "hc-sankey-horizontal" => "HC Sankey (horizontal)",
    "hc-sankey-vertical" => "HC Sankey (vertical)",
    "hc-organization-vertical" => "HC Org chart (vertical)",
    "hc-organization-horizontal" => "HC Org chart (horizontal)"
  }.freeze

  def goal_index_confidence_hierarchy_view?(view = nil)
    GOAL_INDEX_CONFIDENCE_HIERARCHY_VIEWS.include?((view || @view_style).to_s)
  end

  def goal_index_paned_quick_view?(view = nil)
    goal_index_quick_view?(view)
  end

  def goal_index_quick_view?(view = nil)
    (view || @view_style).to_s == "quick_view"
  end

  def goals_paned_quick_view_index_path(organization, goal, filters: nil)
    goals_quick_view_index_path(organization, goal, filters: filters)
  end

  def goals_quick_view_index_path(organization, goal, filters: nil)
    base = (filters || @current_filters || {}).to_h.deep_dup
    base = base.with_indifferent_access if base.respond_to?(:with_indifferent_access)
    goal_index_path_with_footer_params(
      organization,
      filters: base,
      view: "quick_view",
      goal: goal.id
    )
  end

  def goal_index_view_style_valid?(view)
    GOAL_INDEX_VIEW_STYLES.include?(view.to_s)
  end

  def goal_index_view_style_label(view)
    GOAL_INDEX_VIEW_STYLE_LABELS[view.to_s] || view.to_s.humanize
  end

  def goal_index_view_style_groups
    featured = %w[
      confidence_hierarchy
      quick_view
      spreadsheet
      hierarchical-collapsible-hidden-checks
    ]
    classic = %w[
      table cards list network tree nested timeline
      hierarchical-indented hierarchical-collapsible
    ]
    [
      [nil, featured],
      ["More views", classic],
      ["Highcharts Prize lab", Goals::HighchartsVizData::CHART_KINDS]
    ]
  end

  def goal_index_view_style_selector_groups
    goal_index_view_style_groups.map do |header, styles|
      [header, styles.map { |s| [goal_index_view_style_label(s), s] }]
    end
  end

  def goal_spreadsheet_aim(goal)
    progressive_aim = goal.progressive_outcome? ? goal.progressive_current_aim.presence : nil
    initial = goal.initial_confidence.presence
    if progressive_aim.present?
      mismatch = initial.present? && progressive_aim.to_s != initial.to_s
      {
        label: progressive_aim.to_s.humanize,
        source: :progressive,
        mismatch: mismatch,
        mismatch_title: mismatch ? "Differs from initial confidence (#{initial.to_s.humanize})" : nil
      }
    else
      {
        label: initial.present? ? initial.to_s.humanize : "—",
        source: :initial,
        mismatch: false,
        mismatch_title: nil
      }
    end
  end

  def goal_aim_confidence_mismatch?(goal)
    return false unless goal.progressive_outcome?

    progressive_aim = goal.progressive_current_aim.presence
    initial = goal.initial_confidence.presence
    progressive_aim.present? && initial.present? && progressive_aim.to_s != initial.to_s
  end

  def goal_spreadsheet_parent_label(goal)
    parents = goal.linking_goals.to_a.sort_by(&:id)
    return "—".html_safe if parents.empty?

    primary = parents.first
    extra = parents.size - 1
    label = primary.title
    label = "#{label} +#{extra}" if extra.positive?
    link_to label, organization_goal_path(@organization, primary), class: "text-decoration-none"
  end

  def goal_index_path_with_view(organization, view, filters: {})
    goal_index_path_with_footer_params(organization, filters: filters, view: view)
  end

  GOAL_INDEX_SORT_OPTIONS = [
    ["Smart Sort", "smart_sort"],
    ["Most Likely Date", "most_likely_target_date"],
    ["Earliest Date", "earliest_target_date"],
    ["Latest Date", "latest_target_date"],
    ["Created Date", "created_at"],
    ["Title (A-Z)", "title"]
  ].freeze

  GOAL_INDEX_DIRECTION_OPTIONS = [
    ["Ascending", "asc"],
    ["Descending", "desc"]
  ].freeze

  GOAL_INDEX_SPOTLIGHT_OPTIONS = [
    ["Goals overview", "goals_overview"],
    ["Confidence overview", "confidence_overview"],
    ["On / Off / Unclear", "track_status"],
    ["Top priority", "top_priority"],
    ["Recently added", "recently_added"],
    ["Overdue", "overdue"],
    ["None", "none"]
  ].freeze

  def goal_index_sort_label(sort)
    GOAL_INDEX_SORT_OPTIONS.find { |_label, value| value == sort.to_s }&.first || sort.to_s.humanize
  end

  def goal_index_direction_label(direction)
    GOAL_INDEX_DIRECTION_OPTIONS.find { |_label, value| value == direction.to_s }&.first ||
      (direction.presence || "asc").to_s.humanize
  end

  def goal_index_direction_toggle_disabled?(sort)
    sort.to_s == "smart_sort"
  end

  def goal_index_direction_outcome_label(sort, direction)
    descending = direction.to_s == "desc"
    case sort.to_s
    when "title"
      descending ? "Z to A" : "A to Z"
    when "created_at"
      descending ? "Newest first" : "Oldest first"
    when "smart_sort"
      "Direction does not apply to Smart Sort"
    else
      descending ? "Latest first" : "Earliest first"
    end
  end

  def goal_index_direction_toggle_label(sort, direction)
    return goal_index_direction_outcome_label(sort, direction) if goal_index_direction_toggle_disabled?(sort)

    next_direction = direction.to_s == "asc" ? "desc" : "asc"
    "Sort #{goal_index_direction_outcome_label(sort, next_direction)}"
  end

  def goal_index_spotlight_label(spotlight)
    key = spotlight.presence || "confidence_overview"
    GOAL_INDEX_SPOTLIGHT_OPTIONS.find { |_label, value| value == key.to_s }&.first || key.to_s.humanize
  end

  def goal_index_filter_pills(organization, params_source = request.query_parameters)
    Goals::IndexFilterDisplay.pills(params: params_source, organization: organization)
  end

  def goal_index_path_with_footer_params(organization, filters: {}, **overrides)
    params_hash = filters.to_h.deep_dup
    params_hash = params_hash.with_indifferent_access if params_hash.respond_to?(:with_indifferent_access)
    params_hash = params_hash.except("controller", "action", "page", :controller, :action, :page)
    overrides.each { |key, value| params_hash[key] = value }
    organization_goals_path(organization, params_hash)
  end

  TOOLTIP_NESTED_BULK_GOALS_EXAMPLE = <<~TEXT.squish.freeze
    This is here to help you create clear goals the OG way—which means goals that are organized and nested.
    Completion of one thing makes everything else either easier or unnecessary, continuously pushing you toward your ultimate goals!
  TEXT

  def nested_bulk_goals_example_tooltip
    TOOLTIP_NESTED_BULK_GOALS_EXAMPLE
  end

  # Sample bulk paste for nested goal creation (Goals::ParseService). Used by manage/bulk goal forms.
  # Every line ends with the associated object name in parentheses so the pattern is obvious for sub-goals too.
  def nested_bulk_goals_example_text(associated_object_label = nil)
    label = associated_object_label.to_s.strip.presence || "this context"
    suf = " (#{label})"

    (1..3).map do |obj_num|
      kr_block = (1..3).map do |kr|
        activity_lines = (1..3).map { |a| "    #{a}. Activity #{a} under KR #{kr}#{suf}" }.join("\n")
        "* Key Result #{kr} for Objective #{obj_num}#{suf}\n#{activity_lines}"
      end.join("\n")

      "Objective #{obj_num}#{suf}\n#{kr_block}"
    end.join("\n\n")
  end

  def goal_show_section_nav_links(show_observations:)
    links = [
      { id: "what-is-this-goal", label: "What is this goal?", icon: "bi-info-circle", primary: true },
      { id: "actions", label: "Actions", icon: "bi-gear", primary: true },
      { id: "relationships", label: "Parent & child", icon: "bi-diagram-3", primary: true },
      { id: "linked-work", label: "Linked Work", icon: "bi-link-45deg", primary: true },
      { id: "clarity-docs", label: "Clarity docs", icon: "bi-journal-bookmark", primary: true }
    ]
    if show_observations
      links << { id: "observations", label: "Observations", icon: "bi-eye", primary: true }
    end
    links + [
      { id: "descendant-impact", label: "Descendant confidence", icon: "bi-diagram-2", primary: true },
      { id: "check-in", label: goal_confidence_checks_label, icon: "bi-calendar-check", primary: true }
    ]
  end

  def my_growth_goals_section_nav_links
    [
      { id: "active-goals", label: "Active Goals", icon: "bi-lightning-charge", primary: true },
      { id: "active-goal-map", label: "Visualize goal map", icon: "bi-diagram-3", primary: false },
      { id: "active-confidence", label: "Weekly confidence", icon: "bi-calendar-check", primary: false },
      { id: "missing-goals", label: "Missing Goals", icon: "bi-exclamation-diamond", primary: true },
      { id: "missing-draft-goals", label: "Draft goals", icon: "bi-pencil-square", primary: false },
      { id: "missing-work-to-meet", label: "Working to Meet", icon: "bi-exclamation-triangle", primary: false },
      { id: "missing-exceed", label: "Exceed expectation", icon: "bi-graph-up-arrow", primary: false },
      { id: "missing-milestones", label: "Milestone goals", icon: "bi-award", primary: false },
      { id: "goal-history", label: "Goal History", icon: "bi-clock-history", primary: true },
      { id: "goals-by-week", label: "Goals by week", icon: "bi-bullseye", primary: false },
      { id: "completed-goals", label: "Completed goals", icon: "bi-flag", primary: false }
    ]
  end

  CONFIDENCE_AGE_COLORS = {
    fresh: "#198754",
    aging: "#fd7e14",
    stale: "#dc3545",
    never: "#adb5bd"
  }.freeze

  def confidence_age_color(bucket)
    CONFIDENCE_AGE_COLORS.fetch(bucket.to_sym, CONFIDENCE_AGE_COLORS[:never])
  end

  def confidence_arrow_glyph(arrow)
    case arrow.to_sym
    when :up then "↑"
    when :down then "↓"
    when :flat then "–"
    else "·"
    end
  end

  def confidence_arrow_class(arrow)
    case arrow.to_sym
    when :up then "text-success"
    when :down then "text-danger"
    else "text-muted"
    end
  end

  def confidence_agreement_glyph(state)
    case state.to_sym
    when :in_step then "="
    when :should_be_higher then "▲"
    when :should_be_lower then "▼"
    when :no_check then "?"
    else "·"
    end
  end

  def confidence_agreement_class(state)
    case state.to_sym
    when :in_step then "text-success border-success"
    when :should_be_higher then "text-primary border-primary"
    when :should_be_lower then "text-danger border-danger"
    when :no_check then "text-muted border-secondary"
    else "text-muted border-0"
    end
  end

  def confidence_agreement_title(agreement)
    avg = agreement.child_avg && format("%.0f%%", agreement.child_avg)
    own = agreement.own && "#{agreement.own}%"
    low = agreement.child_min && "#{agreement.child_min}%"
    high = agreement.child_max && "#{agreement.child_max}%"

    case agreement.state
    when :in_step
      "In step with what is below it — children average #{avg}, this goal says #{own}."
    when :should_be_higher
      "Confidence here should probably be HIGHER. Its children average #{avg} (lowest #{low}, highest #{high}), but this goal says only #{own}."
    when :should_be_lower
      "Confidence here should probably be LOWER. Its children average #{avg} (lowest #{low}), yet this goal says #{own}."
    when :no_check
      "No check of its own. Its #{agreement.child_count} children average #{avg} (lowest #{low}), so that is the only evidence here."
    else
      "Nothing beneath this goal carries a check."
    end
  end

  def confidence_pct(value)
    return "—" if value.nil?

    "#{value.round}%"
  end

  def confidence_check_travel_title(row)
    first = row.first_check_in
    latest = row.latest_check_in
    return "No confidence history yet." unless first && latest

    delta = row.own_percentage && first.confidence_percentage && (row.own_percentage - first.confidence_percentage)
    delta_label = delta ? format("%+dpp", delta) : "·"
    [
      "FIRST CHECK · #{first.check_in_week_start.strftime('%m/%d/%y')}",
      "#{first.confidence_percentage}%",
      first.confidence_reason.presence,
      "LATEST CHECK · #{latest.check_in_week_start.strftime('%m/%d/%y')}",
      "#{latest.confidence_percentage}% (#{delta_label})",
      latest.confidence_reason.presence
    ].compact.join("\n")
  end

  def confidence_check_travel_multiline?(row)
    first = row.first_check_in
    latest = row.latest_check_in
    first.present? && latest.present?
  end

  def confidence_track_status(goal, check_in)
    return :future if goal.started_at.present? && goal.started_at.to_date > Date.current
    return :draft if goal.started_at.nil?
    return :empty if check_in.blank?

    goal.on_track_status_for_check_in(check_in)
  end

  def confidence_track_title(goal, check_in, status = nil)
    status ||= confidence_track_status(goal, check_in)
    age = Goals::ConfidenceAge.age_label(check_in)

    case status
    when :future
      "Future — this goal has a start date in the future, so On Track / Off Track does not apply yet."
    when :draft
      "Draft — this goal has not been started, so On Track / Off Track does not apply yet."
    when :empty, :na
      "No confidence check yet — record a check to see On Track / Off Track."
    when :stale
      "Stale — last check was #{age} ago (more than 21 days). On Track / Off Track is hidden until a fresher check."
    when :good_green, :green
      "On Track — confidence fits the expected band for time remaining. Last check #{age} ago."
    when :yellow
      "Barely On-Track — confidence is in the lower On Track band for time remaining. Last check #{age} ago."
    when :red
      "Off Track — confidence is below the expected band for time remaining. Last check #{age} ago."
    else
      "Track status unavailable."
    end
  end

  def confidence_overview_owner_team_label(goal)
    owner = goal.owner
    return "Unknown" unless owner

    if goal.owner_type == "Team"
      "Team: #{owner.display_name.presence || owner.name}"
    elsif goal.owner_type.in?(%w[Department Organization Company])
      "#{goal.owner_type}: #{owner.display_name.presence || owner.name}"
    elsif goal.owner_type == "CompanyTeammate"
      team_names = owner.teams.map { |team| team.display_name.presence || team.name }.compact
      person_name = owner.person&.display_name || "Unknown"
      team_names.any? ? "#{person_name} · #{team_names.join(', ')}" : person_name
    else
      goal_owner_display_name(goal)
    end
  end

  def confidence_overview_least_confident_popover(aggregates)
    goals = Array(aggregates.least_confident_goals)
    return "No checked goals in this filter." if goals.empty?

    items = goals.map do |goal|
      first = @confidence_hierarchy&.first_check_in(goal)
      latest = @confidence_hierarchy&.latest_check_in(goal)
      started = first&.confidence_percentage.nil? ? "—" : "#{first.confidence_percentage.round}%"
      now = latest&.confidence_percentage.nil? ? "—" : "#{latest.confidence_percentage.round}%"
      <<~HTML.squish
        <div class="mb-2">
          <div class="fw-semibold">#{h(goal.title)}</div>
          <div>#{h(confidence_overview_owner_team_label(goal))}</div>
          <div>Started at #{h(started)} · now #{h(now)}</div>
        </div>
      HTML
    end
    items.join
  end

  def confidence_overview_average_popover(aggregates)
    counts = aggregates.track_counts || {}
    <<~HTML.squish
      <table class="table table-sm mb-0 small">
        <tbody>
          <tr><td>No confidence checks</td><td class="text-end">#{counts[:no_check].to_i}</td></tr>
          <tr><td>On track</td><td class="text-end">#{counts[:on_track].to_i}</td></tr>
          <tr><td>Off track</td><td class="text-end">#{counts[:off_track].to_i}</td></tr>
          <tr><td>Stale</td><td class="text-end">#{counts[:stale].to_i}</td></tr>
        </tbody>
      </table>
    HTML
  end

  def confidence_overview_biggest_drop_popover(aggregates)
    rows = Array(aggregates.biggest_drops)
    return "No goals have dropped from their first check." if rows.empty?

    body = rows.map do |row|
      <<~HTML.squish
        <div class="mb-2">
          <div class="fw-semibold">#{h(row.goal.title)}</div>
          <div>#{h(confidence_pct(row.first_confidence))} → #{h(confidence_pct(row.latest_confidence))} (#{format('%+dpp', row.delta.round)})</div>
        </div>
      HTML
    end.join
    body
  end

  def confidence_hierarchy_start_date_label(goal)
    if goal.started_at.blank?
      "Not started"
    else
      goal.started_at.to_date.strftime("%b %-d, %Y")
    end
  end

  def confidence_hierarchy_starting_confidence_label(goal, first_check_in: nil)
    if first_check_in&.confidence_percentage
      "#{first_check_in.confidence_percentage.round}%"
    elsif goal.initial_confidence.present?
      goal.initial_confidence.to_s.humanize
    else
      "—"
    end
  end

  def goal_index_spotlight_valid?(spotlight)
    GOAL_INDEX_SPOTLIGHT_OPTIONS.any? { |_label, value| value == spotlight.to_s }
  end

  def confidence_overview_hill_stacks(aggregates, hierarchy: @confidence_hierarchy)
    Array(aggregates.dots).group_by { |dot| dot[:confidence].to_i.clamp(0, 100) }
      .sort_by(&:first)
      .map do |confidence, dots|
        {
          confidence: confidence,
          items: dots.map do |dot|
            goal = hierarchy&.goal_for(dot[:goal_id])
            {
              goal_id: dot[:goal_id],
              title: dot[:title],
              confidence: dot[:confidence],
              goal: goal,
              image_html: goal ? goal_owner_image_content(goal, size: 20) : nil
            }
          end
        }
      end
  end

  def confidence_overview_chart_payload(aggregates)
    {
      floor: aggregates.least_confident,
      average: aggregates.average_confidence&.round(1),
      points: aggregates.dots.map do |dot|
        {
          goal_id: dot[:goal_id],
          title: dot[:title],
          confidence: dot[:confidence],
          first_confidence: dot[:first_confidence],
          lane: dot[:lane],
          color: confidence_age_color(dot[:age_bucket])
        }
      end,
      tails: aggregates.dots.filter_map do |dot|
        next if dot[:first_confidence].nil? || dot[:delta].nil? || dot[:delta].zero?

        {
          title: dot[:title],
          from: dot[:first_confidence],
          to: dot[:confidence],
          lane: dot[:lane],
          color: dot[:delta].negative? ? "#dc3545" : "#198754"
        }
      end
    }
  end
end

