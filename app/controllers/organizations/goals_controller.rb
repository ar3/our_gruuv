class Organizations::GoalsController < Organizations::OrganizationNamespaceBaseController
  include ClarityLibraryObjectLinking
  include Organizations::AssignsEmbeddedGoalsList

  before_action :authenticate_person!
  before_action :set_goal, only: [:show, :edit, :update, :destroy, :start, :check_in, :set_timeframe, :undelete, :weekly_update, :showcase, :quick_view, :choose_clarity_document, :link_clarity_documents]
  
  after_action :verify_authorized
  after_action :verify_policy_scoped, only: :index
  
  def index
    authorize company, :view_goals?

    @owner_keys = Goals::StructuralOwnerKeysFilter.normalize_keys(params[:owner_keys])
    @customized_owner_view = Goals::StructuralOwnerKeysFilter.customized?(@owner_keys)
    
    # Check for special filters
    @everyone_in_company_filter = params[:owner_id] == 'everyone_in_company'
    @created_by_me_filter = params[:owner_id] == 'created_by_me'
    @my_relevant_goals_filter = params[:owner_id] == 'my_relevant_goals'
    @all_my_teams_filter = params[:owner_id] == 'all_my_teams'
    @my_department_filter = params[:owner_id] == 'my_department'
    @my_employees_filter = params[:owner_id] == 'my_employees'
    @my_employees_hierarchy_filter = params[:owner_id] == 'my_employees_hierarchy'
    special_owner_filter = special_goals_owner_filter?

    # Parse owner_id if it's in format "Type_ID" (e.g., "CompanyTeammate_123", "Company_456")
    if !@customized_owner_view && !special_owner_filter && params[:owner_id].present? && params[:owner_id].include?('_') && params[:owner_type].blank?
      owner_type, owner_id = params[:owner_id].split('_', 2)
      params[:owner_type] = owner_type
      params[:owner_id] = owner_id
    end
    # Dropdown uses "Company" label but Goal stores owner_type as Organization
    params[:owner_type] = 'Organization' if params[:owner_type] == 'Company'

    # Current teammate already ensured by ensure_teammate_matches_organization
    current_teammate = current_company_teammate

    # Default to logged in user if no owner is selected (unless using special filters or customized multi-owner)
    unless @customized_owner_view || special_owner_filter || (params[:owner_type].present? && params[:owner_id].present?)
      if current_teammate
        params[:owner_type] = 'CompanyTeammate'
        params[:owner_id] = current_teammate.id.to_s
      else
        @goals = policy_scope(Goal.none)
        @view_style = params[:view] || 'hierarchical-collapsible'
        @view_style = 'hierarchical-collapsible' unless helpers.goal_index_view_style_valid?(@view_style)
        @goal_count = 0
        @show_performance_warning = false
        selected_statuses = normalized_status_filters(params)
        @current_filters = {
          timeframe: params[:timeframe],
          goal_type: params[:goal_type],
          status: selected_statuses,
          sort: params[:sort],
          direction: params[:direction],
          view: @view_style,
          spotlight: params[:spotlight],
          owner_type: params[:owner_type],
          owner_id: params[:owner_id],
          owner_keys: @owner_keys.presence,
          show_deleted: selected_statuses.include?('archived') ? '1' : nil,
          show_completed: selected_statuses.include?('completed') ? '1' : nil,
          prompt_id: params[:prompt_id].presence
        }
        return
      end
    end
    
    # Start with goals visible to the teammate (filtered by company_id via policy scope)
    @goals = policy_scope(Goal)
    selected_statuses = normalized_status_filters(params)
    show_deleted = selected_statuses.include?('archived')
    show_completed = selected_statuses.include?('completed')

    @goals = Goals::FilterQuery.new(@goals).call(
      show_deleted: show_deleted,
      show_completed: show_completed
    )

    # Apply owner or special filter
    if @customized_owner_view
      @goals = Goals::StructuralOwnerKeysFilter.call(relation: @goals, keys: @owner_keys)
    elsif @everyone_in_company_filter
      # Filter for goals with "everyone_in_company" privacy level (ignore owner).
      # Do not apply .active here — FilterQuery already applied show_deleted/show_completed;
      # we want to show all public goals (draft, active, completed) per user prefs.
      @goals = @goals.where(privacy_level: 'everyone_in_company')
    elsif @created_by_me_filter
      # Filter for goals created by the current teammate
      @goals = @goals.where(creator: current_teammate)
    elsif @my_relevant_goals_filter
      # "My relevant goals": active goals that are either company-wide (everyone_in_company)
      # or owned by the current teammate.
      @goals = @goals.active.merge(my_relevant_goals_condition(current_teammate))
    elsif @all_my_teams_filter
      company_for_teams = @organization.root_company || @organization
      @viewer_teams_for_filter = teams_for_teammate(current_teammate, company_for_teams)
      team_ids = @viewer_teams_for_filter.map(&:id)
      @goals = if team_ids.any?
                 @goals.where(owner_type: 'Team', owner_id: team_ids)
               else
                 @goals.none
               end
    elsif @my_department_filter
      apply_my_department_goals_filter!(current_teammate)
    elsif @my_employees_filter || @my_employees_hierarchy_filter
      apply_my_employees_goals_filter!(current_teammate)
    elsif params[:owner_type] == 'Department' && params[:owner_id].present?
      department = Department.find_by(id: params[:owner_id])
      @goals = Goals::RelatedToDepartmentQuery.call(relation: @goals, department: department)
    else
      # Filter by owner
      @goals = @goals.where(owner_type: params[:owner_type], owner_id: params[:owner_id])
    end


    # Apply prompt filter: restrict to goals associated with this prompt + their descendant hierarchy
    if params[:prompt_id].present?
      company = @organization.root_company || @organization
      @filter_prompt = Prompt.find_by(id: params[:prompt_id])
      @filter_prompt = nil if @filter_prompt && @filter_prompt.company_teammate.organization.id != company.id
      if @filter_prompt
        prompt_goal_ids = @filter_prompt.goals.pluck(:id)
        all_ids = prompt_goal_ids.dup
        current_level = prompt_goal_ids.dup
        while current_level.any?
          child_ids = GoalLink.where(parent_id: current_level).pluck(:child_id).uniq
          child_ids.each { |id| all_ids << id unless all_ids.include?(id) }
          current_level = child_ids
        end
        @goals = @goals.where(id: all_ids)
      end
    end
    
    preference = goals_list_preference_service
    if params[:persist].to_s == "all" && (params[:view].present? || params[:spotlight].present?)
      view = helpers.goal_index_view_style_valid?(params[:view]) ? params[:view].to_s : Goals::EmbeddedListPreference::DEFAULT_VIEW
      spotlight = helpers.goal_index_spotlight_valid?(params[:spotlight]) ? params[:spotlight].to_s : Goals::EmbeddedListPreference::DEFAULT_SPOTLIGHT
      preference.save_all_lists!(view: view, spotlight: spotlight)
      redirect_params = request.query_parameters.except("persist", "view", "spotlight", "controller", "action", "organization_id")
      redirect_to organization_goals_path(@organization, redirect_params)
      return
    end

    resolved = preference.resolve_index(view_param: params[:view], spotlight_param: params[:spotlight])
    @goals_list_preference = resolved
    @view_style = resolved.view
    spotlight_param = resolved.spotlight

    # Apply filters
    @goals = apply_timeframe_filter(@goals, params[:timeframe])
    @goals = apply_goal_type_filter(@goals, params[:goal_type])
    pre_status_goals = @goals
    @goals = apply_status_filter(@goals, selected_statuses)
    expanded_ids = Goals::IncludeAncestorGoals.expanded_ids(matching: @goals, candidates: pre_status_goals)
    @goals = pre_status_goals.where(id: expanded_ids)
    # Spotlights never narrow the list — only summarize (or link into filters explicitly).

    # Spotlight stats from the same filtered set as the list below
    if spotlight_param == 'goals_overview'
      @spotlight_stats = helpers.calculate_goals_overview_stats(@goals)
    elsif spotlight_param == 'track_status'
      @track_status_spotlight = Goals::TrackStatusSpotlight.new(goals: @goals).call
    elsif spotlight_param.in?(%w[top_priority recently_added overdue])
      @filter_spotlight = helpers.goal_filter_spotlight_presentation(spotlight_param, @goals)
    end

    # Apply sorting
    @goals = apply_sorting(@goals, params[:sort], params[:direction])
    
    # Eager load links for table/cards/list/spreadsheet to avoid N+1.
    # Note: owner is polymorphic so we cannot use includes(owner: :person).
    if @view_style.in?(%w[table cards list spreadsheet])
      @goals = @goals.includes(:outgoing_links, incoming_links: :parent)
    end

    # Eager load prompt associations for hierarchical views (goal node shows "In reflection: ...").
    # Note: owner is polymorphic so we cannot use includes(owner: :person).
    if @view_style.in?(%w[hierarchical-collapsible hierarchical-collapsible-hidden-checks hierarchical-indented])
      @goals = @goals.includes(
        prompt_goals: { prompt: :prompt_template },
        goal_associations: :associable
      )
    end
    
    # Soft-status / on-track chips for Prize viz styles that are not HierarchyWithCheckInsQuery-backed.
    soft_status_views = %w[spreadsheet hierarchical-indented tree network nested] + Goals::HighchartsVizData::CHART_KINDS
    if @view_style.in?(soft_status_views)
      goal_ids = @goals.unscope(:includes).pluck(:id)
      @most_recent_check_ins_by_goal = GoalCheckIn
        .where(goal_id: goal_ids)
        .includes(:confidence_reporter, :goal)
        .recent
        .group_by(&:goal_id)
        .transform_values { |check_ins| check_ins.first }
    end
    
    @goal_child_sort = params[:sort].presence || 'most_likely_target_date'
    @goal_child_sort_direction = params[:direction]

    # For hierarchical-collapsible views, build hierarchy with check-ins and permissions
    if @view_style.in?(%w[hierarchical-collapsible hierarchical-collapsible-hidden-checks])
      @goal_hierarchy = Goals::HierarchyWithCheckInsQuery.new(
        goals: @goals,
        current_person: current_person,
        organization: @organization,
        sort: @goal_child_sort,
        direction: @goal_child_sort_direction
      ).call
      
      # Also expose individual maps for fallback rendering
      @most_recent_check_ins_by_goal = @goal_hierarchy[:most_recent_check_ins_by_goal]
      @current_week_check_ins_by_goal = @goal_hierarchy[:current_week_check_ins_by_goal]
      @can_check_in_goals = @goal_hierarchy[:can_check_in_goals]
    end

    if spotlight_param == 'confidence_overview' || helpers.goal_index_confidence_hierarchy_view?(@view_style)
      @confidence_hierarchy = Goals::ConfidenceHierarchy.new(
        goals: @goals.to_a,
        sort: @goal_child_sort,
        direction: @goal_child_sort_direction
      )
      @confidence_overview_aggregates = @confidence_hierarchy.aggregates if spotlight_param == 'confidence_overview'
      if helpers.goal_index_confidence_hierarchy_view?(@view_style)
        @confidence_hierarchy_rows = @confidence_hierarchy.tree_rows
        assign_confidence_hierarchy_check_in_maps!(@goals)
        assign_paned_quick_view_selection! if helpers.goal_index_paned_quick_view?(@view_style)
      end
    end
    
    # Performance check for visualizations
    @goal_count = @goals.count
    @show_performance_warning = @goal_count > 100 && (
      %w[network tree nested timeline] + Goals::HighchartsVizData::CHART_KINDS
    ).include?(@view_style)

    # Store filter/sort params for view
    @current_filters = {
      timeframe: params[:timeframe],
      goal_type: params[:goal_type],
      status: selected_statuses,
      sort: params[:sort] || 'most_likely_target_date',
      direction: params[:direction],
      view: @view_style,
      spotlight: spotlight_param,
      owner_type: (@customized_owner_view || special_goals_owner_filter?) ? nil : params[:owner_type],
      owner_id: @customized_owner_view ? 'customized_view' : (special_goals_owner_filter_param || params[:owner_id]),
      owner_keys: @customized_owner_view ? @owner_keys : nil,
      show_deleted: show_deleted ? '1' : nil,
      show_completed: show_completed ? '1' : nil,
      prompt_id: params[:prompt_id].presence,
      return_url: params[:return_url].presence,
      return_text: params[:return_text].presence,
      goal: (helpers.goal_index_paned_quick_view?(@view_style) ? @paned_quick_view_goal&.id : nil)
    }.compact
    
    # Set current spotlight for view
    @current_spotlight = spotlight_param

    @goals_empty_filter_fallback = if @goals.empty?
                                     empty_owner_type = params[:owner_type]
                                     empty_owner_id = params[:owner_id]
                                     if @my_department_filter && @department_for_filter.present?
                                       empty_owner_type = 'Department'
                                       empty_owner_id = @department_for_filter.id
                                     end
                                     Goals::EmptyFilterFallback.call(
                                       organization: @organization,
                                       viewer: current_teammate,
                                       all_my_teams_filter: @all_my_teams_filter,
                                       everyone_in_company_filter: @everyone_in_company_filter || (@my_department_filter && @my_department_missing),
                                       created_by_me_filter: @created_by_me_filter,
                                       my_relevant_goals_filter: @my_relevant_goals_filter,
                                       my_employees_filter: @my_employees_filter,
                                       my_employees_hierarchy_filter: @my_employees_hierarchy_filter,
                                       owner_type: empty_owner_type,
                                       owner_id: empty_owner_id,
                                       viewer_teams: @viewer_teams_for_filter,
                                       can_create_goals: policy(Goal).create?,
                                       can_view_goals_health: policy(@organization).goals_health?
                                     )
                                   end
  end

  
  def showcase
    authorize @goal, :show?

    descendant_ids = descendant_hierarchy_ids_for(@goal)
    subtree_ids = ([@goal.id] + descendant_ids).uniq
    goals = policy_scope(Goal).where(id: subtree_ids, deleted_at: nil)
    @showcase_goal = @goal
    @embedded_goals_root_goal_ids = [@goal.id]

    redirected = assign_embedded_goals_list!(
      goals: goals,
      surface: :showcase,
      object: @goal,
      redirect_path: showcase_organization_goal_path(@organization, @goal)
    )
    return if redirected

    load_goal_linked_clarity_preview!
  end

  def quick_view
    authorize @goal, :show?
    unless turbo_frame_request?
      redirect_to organization_goals_path(@organization, view: "paned_quick_view", goal: @goal.id)
      return
    end

    descendant_ids = descendant_hierarchy_ids_for(@goal)
    subtree_ids = ([@goal.id] + descendant_ids).uniq
    goals = policy_scope(Goal).where(id: subtree_ids, deleted_at: nil).to_a
    goals = [@goal] + goals.reject { |g| g.id == @goal.id } unless goals.any? { |g| g.id == @goal.id }

    @confidence_hierarchy = Goals::ConfidenceHierarchy.new(
      goals: goals,
      root_goal_ids: [@goal.id],
      sort: params[:sort].presence || "most_likely_target_date",
      direction: params[:direction]
    )
    @paned_quick_view_row = @confidence_hierarchy.row_for(@goal, depth: 0, section_root: true)
    assign_confidence_hierarchy_check_in_maps!(goals)
  end

  def show
    authorize @goal
    
    # Load all check-ins chronologically (oldest first) for display
    @all_check_ins = @goal.goal_check_ins
      .includes(:confidence_reporter)
      .order(check_in_week_start: :asc)
    
    # Load check-in data when the current-week form is shown (started goals, or unstarted check-in eligible)
    if @goal.completed_at.nil? && @goal.deleted_at.nil? && (@goal.started_at.present? || @goal.check_in_eligible?)
      @current_week_start = Date.current.beginning_of_week(:monday)
      @current_check_in = @goal.goal_check_ins
        .for_week(@current_week_start)
        .includes(:confidence_reporter)
        .first
      
      # Load last check-in (most recent before current week)
      @last_check_in = @goal.goal_check_ins
        .where('check_in_week_start < ?', @current_week_start)
        .includes(:confidence_reporter)
        .recent
        .first
    end
    
    # Preload check-ins for linked goals (for displaying check-in info and status icons)
    # Load linked goals explicitly to include completed/deleted goals
    linked_goal_ids = (@goal.outgoing_links.pluck(:child_id) + @goal.incoming_links.pluck(:parent_id)).uniq
    if linked_goal_ids.any?
      # Load all linked goals including completed and deleted
      @linked_goals = Goal.where(id: linked_goal_ids).index_by(&:id)
      
      # Preload check-ins for linked goals
      @goal.outgoing_links.includes(child: :goal_check_ins).load
      @goal.incoming_links.includes(parent: :goal_check_ins).load
      
      # Reload associations to use the explicitly loaded goals
      @goal.outgoing_links.each do |link|
        link.association(:child).target = @linked_goals[link.child_id] if @linked_goals[link.child_id]
      end
      @goal.incoming_links.each do |link|
        link.association(:parent).target = @linked_goals[link.parent_id] if @linked_goals[link.parent_id]
      end
      
      @linked_goal_check_ins = GoalCheckIn
        .where(goal_id: linked_goal_ids)
        .includes(:confidence_reporter, :goal)
        .recent
        .group_by(&:goal_id)
        .transform_values { |check_ins| check_ins.first }
    else
      @linked_goals = {}
      @linked_goal_check_ins = {}
    end

    # Load prompt and MAAP associations for display
    @prompt_goals = @goal.prompt_goals.includes(:prompt, prompt: :prompt_template).order(created_at: :desc)
    @goal_associations = @goal.goal_associations.includes(:associable).order(created_at: :desc)
    @goal_linked_works = @goal.goal_linked_works.ordered
    @asana_connected_for_linked_work = AsanaService.new(current_company_teammate).authenticated?
    @slack_lists_ready_for_linked_work = LinkedWork::SlackConnection.new(current_company_teammate).lists_ready?
    @jira_ready_for_linked_work = LinkedWork::JiraConnection.new(current_company_teammate).work_ready?
    load_goal_linked_clarity_preview!

    # Progress chart data for Progress card (only when started and has target date; chart shown only when also has check-in)
    @progress_chart_data = Goals::ProgressChartDataBuilder.call(goal: @goal) if @goal.started_at.present? && (@goal.earliest_target_date.present? || @goal.most_likely_target_date.present? || @goal.latest_target_date.present?)

    load_descendant_impact_for_show!

    @show_goal_observations_section = false
    @goal_observations = []
    @goal_observations_pagy = nil
    if policy(company).view_observations? || policy(Observation).create?
      @show_goal_observations_section = true
      if policy(company).view_observations?
        goal_obs_params = { goal_id: @goal.id.to_s, sort: 'observed_at_desc' }
        obs_query = ObservationsQuery.new(@organization, goal_obs_params, current_person: current_person)
        relation = obs_query.call
        total = relation.count
        @goal_observations_pagy = Pagy.new(count: total, page: params[:goal_observations_page] || 1, items: 25)
        @goal_observations = relation
          .includes(:observer, { observed_teammates: :person }, :observation_ratings, :notifications)
          .limit(@goal_observations_pagy.items)
          .offset(@goal_observations_pagy.offset)
        preload_rateables_for_observations(@goal_observations)
      end
    end
  end
  
  def weekly_update
    authorize @goal, :show?

    redirect_to organization_goal_path(@organization, @goal, anchor: 'check-in')
  end
  
  def new
    company = @organization.root_company || @organization
    @goal = Goal.new(company: company)
    authorize @goal
    
    @form = GoalForm.new(@goal)
    @form.current_person = current_person
    @form.current_teammate = current_company_teammate
    # Set defaults
    @form.goal_type = 'inspirational_objective' # Default to objective
    @form.privacy_level = 'only_creator_owner_and_managers'
    @form.earliest_target_date = nil
    @form.latest_target_date = nil
    # Default owner to current teammate if they have a CompanyTeammate record
    # Only set default if not provided in query string params
    unless params[:owner_id].present? || params[:owner_type].present?
      if @form.current_teammate
        @form.owner_id = "CompanyTeammate_#{@form.current_teammate.id}"
      end
    else
      # Parse owner from query string if provided
      if params[:owner_id].present?
        if params[:owner_id].include?('_')
          # Already in unified format
          @form.owner_id = params[:owner_id]
        elsif params[:owner_type].present?
          @form.owner_type = params[:owner_type]
          @form.owner_id = params[:owner_id]
        end
      end
    end
    authorize @goal
  end
  
  def create
    authorize Goal.new

    unless current_company_teammate.present?
      flash[:alert] = 'You must be a company teammate to create goals'
      flash.now[:alert] = flash[:alert]
      @goal = Goal.new(company: @organization.root_company || @organization)
      @form = GoalForm.new(@goal)
      @form.current_person = current_person
      @form.current_teammate = nil
      @form.privacy_level = 'only_creator_owner_and_managers'
      render :new, status: :unprocessable_entity
      return
    end

    company = @organization.root_company || @organization
    @goal = Goal.new(company: company)
    @form = GoalForm.new(@goal)
    @form.current_person = current_person
    @form.current_teammate = current_company_teammate

    goal_params = params[:goal] || {}
    create_mode = goal_params[:progressive_create_mode].to_s
    goal_type = goal_params[:goal_type].to_s

    if goal_type == "progressive_outcome" && create_mode == "expand_now"
      result = Goals::ExpandProgressiveOutcome.call(
        organization: @organization,
        current_person: current_person,
        current_teammate: current_company_teammate,
        attrs: goal_params
      )
      if result.ok?
        redirect_to organization_goal_path(@organization, result.parent, anchor: 'check-in'),
          return_text: 'Edit Goal / Add Child Goals',
          notice: "Progressive Outcome expanded into #{result.children.size} aims under a parent goal."
      else
        @form.validate(goal_params)
        flash.now[:alert] = result.error
        render :new, status: :unprocessable_entity
      end
      return
    end

    if @form.validate(goal_params) && @form.save
      EngagementHealth.schedule_refresh_for_goal(@goal)
      redirect_to organization_goal_path(@organization, @goal, anchor: 'check-in'),
        return_text: 'Edit Goal / Add Child Goals',
        notice: 'Goal was successfully created.'
    else
      flash.now[:alert] = @form.errors.full_messages.join(', ')
      render :new, status: :unprocessable_entity
    end
  end

  def bulk_new
    authorize Goal.new
    # Resolve owner from params, or default to current teammate (already ensured by ensure_teammate_matches_organization)
    @owner = resolve_owner_for_bulk(current_company_teammate)
    @owner ||= current_company_teammate
    unless @owner
      redirect_to organization_goals_path(@organization),
                  alert: 'You must be a company teammate to bulk create goals.'
      return
    end
    @owner_param = build_owner_param_for_bulk
  end

  def select_create
    authorize Goal.new, :select_create?
    company = @organization.root_company || @organization
    subject_teammate = resolve_select_create_subject_teammate(company)
    unless subject_teammate
      redirect_to organization_goals_path(@organization),
                  alert: 'You must be a company teammate to create goals.'
      return
    end

    @return_url = params[:return_url].presence
    @return_text = params[:return_text].presence
    @subject_teammate = subject_teammate
    @subject_is_current_user = subject_teammate.id == current_company_teammate&.id

    personal_owner = "CompanyTeammate_#{subject_teammate.id}"
    company_owner = company ? "Company_#{company.id}" : nil
    team = default_team_for_goal_create(subject_teammate, company)
    department = default_department_for_goal_create(subject_teammate)
    subject_name = subject_teammate.person&.casual_name.presence || subject_teammate.person&.display_name || 'this teammate'

    @create_scopes = [
      {
        key: :personal,
        label: 'Personal',
        description: @subject_is_current_user ? 'Goals you own as a teammate.' : "Goals owned by #{subject_name} as a teammate.",
        icon: 'bi-person',
        owner_id: personal_owner,
        owner_label: subject_name,
        owner_record: subject_teammate,
        hint: nil
      },
      {
        key: :team,
        label: 'Team',
        description: @subject_is_current_user ? 'Goals owned by a team you belong to.' : "Goals owned by a team #{subject_name} belongs to.",
        icon: 'bi-people',
        owner_id: team ? "Team_#{team.id}" : nil,
        owner_label: team&.display_name,
        owner_record: team,
        hint: team ? nil : (@subject_is_current_user ? 'Join a team first, then come back — or pick a team owner on the create page.' : "#{subject_name} is not on a team yet — pick a team owner on the create page.")
      },
      {
        key: :department,
        label: 'Department',
        description: @subject_is_current_user ? 'Goals owned by your department.' : "Goals owned by #{subject_name}'s department.",
        icon: 'bi-building',
        owner_id: department ? "Department_#{department.id}" : nil,
        owner_label: department&.display_name,
        owner_record: department,
        hint: department ? nil : (@subject_is_current_user ? 'No department on your current position — pick a department owner on the create page.' : "No department on #{subject_name}'s current position — pick a department owner on the create page.")
      },
      {
        key: :company,
        label: 'Company',
        description: 'Goals owned by the company.',
        icon: 'bi-building-fill',
        owner_id: company_owner,
        owner_label: company&.display_name,
        owner_record: company,
        hint: nil
      }
    ]

    render layout: 'overlay'
  end

  def bulk_create
    authorize Goal.new
    @owner = resolve_owner_for_bulk(current_company_teammate)
    unless @owner
      redirect_to organization_goals_path(@organization),
                  alert: 'Please select an owner to bulk create goals.'
      return
    end

    bulk_goal_titles = params[:bulk_goal_titles].to_s
    parse_result = Goals::ParseService.new(bulk_goal_titles, 'quantitative_key_result').call

    if parse_result[:errors].any?
      redirect_to bulk_new_organization_goals_path(@organization, owner_id: build_owner_param_for_bulk),
                  alert: parse_result[:errors].join(' ')
      return
    end

    if parse_result[:goals].empty?
      redirect_to bulk_new_organization_goals_path(@organization, owner_id: build_owner_param_for_bulk),
                  alert: 'Please enter at least one goal.'
      return
    end

    # Determine privacy level based on owner type:
    # - Organization owner (Company/Department/Team) -> everyone_in_company
    # - Teammate owner -> only_creator_owner_and_managers
    privacy = privacy_level_for_owner(@owner)

    service = Goals::BulkCreateUnlinkedService.new(
      @organization,
      current_person,
      current_company_teammate,
      @owner,
      parse_result[:goals],
      default_goal_type: 'quantitative_key_result',
      privacy_level: privacy
    )

    if service.call
      count = service.created_goals.size
      redirect_to organization_goals_path(@organization, owner_id: build_owner_param_for_bulk),
                  notice: "#{count} #{'goal'.pluralize(count)} created successfully."
    else
      redirect_to bulk_new_organization_goals_path(@organization, owner_id: build_owner_param_for_bulk),
                  alert: service.errors.join(' ')
    end
  end
  
  def edit
    authorize @goal
    
    @form = GoalForm.new(@goal)
    @form.current_person = current_person
    @form.current_teammate = current_company_teammate
  end
  
  def update
    authorize @goal

    @form = GoalForm.new(@goal)
    @form.current_person = current_person
    @form.current_teammate = current_company_teammate
    
    goal_params = params[:goal] || {}
    apply_progressive_manual_override_flag!(@goal, goal_params)

    if @form.validate(goal_params) && @form.save
      EngagementHealth.schedule_refresh_for_goal(@goal)
      redirect_to organization_goal_path(@organization, @goal), 
                  notice: 'Goal was successfully updated.'
    else
      render :edit, status: :unprocessable_entity
    end
  end
  
  def destroy
    authorize @goal
    
    @goal.soft_delete!
    EngagementHealth.schedule_refresh_for_goal(@goal)
    redirect_to organization_goals_path(@organization), 
                notice: 'Goal was successfully deleted.'
  end
  
  def undelete
    authorize @goal, :update?
    
    @goal.update!(deleted_at: nil)
    EngagementHealth.schedule_refresh_for_goal(@goal)
    redirect_to organization_goal_path(@organization, @goal),
                notice: 'Goal was successfully restored.'
  end
  
  def start
    authorize @goal, :update?
    
    if @goal.started_at.present?
      redirect_path = params[:parent_goal_id].present? ? 
        organization_goal_path(@organization, params[:parent_goal_id]) : 
        organization_goal_path(@organization, @goal)
      redirect_to redirect_path,
                  alert: 'Goal has already been started.'
      return
    end
    
    if @goal.update(started_at: Time.current)
      EngagementHealth.schedule_refresh_for_goal(@goal)
      redirect_path = params[:parent_goal_id].present? ? 
        organization_goal_path(@organization, params[:parent_goal_id]) : 
        organization_goal_path(@organization, @goal)
      redirect_to redirect_path,
                  notice: 'Goal started successfully.'
    else
      redirect_path = params[:parent_goal_id].present? ? 
        organization_goal_path(@organization, params[:parent_goal_id]) : 
        organization_goal_path(@organization, @goal)
      redirect_to redirect_path,
                  alert: 'Failed to start goal.'
    end
  end

  def advance_progressive_aim
    authorize @goal, :update?

    result = Goals::AdvanceProgressiveAim.call(
      goal: @goal,
      current_person: current_person,
      current_teammate: current_company_teammate
    )

    if result.ok?
      redirect_to organization_goal_path(@organization, result.next_goal, anchor: "check-in"),
                  notice: "Hit #{@goal.progressive_current_aim || 'commit'}; now aiming at #{result.next_goal.progressive_current_aim}."
    else
      redirect_to organization_goal_path(@organization, @goal),
                  alert: result.error
    end
  end
  
  def check_in
    authorize @goal, :show?
    
    # Check authorization for check-in
    check_in_record = GoalCheckIn.new(goal: @goal)
    authorize check_in_record, :create?
    
    # Check authorization for goal update if target date is being updated
    if params[:most_likely_target_date].present?
      authorize @goal, :update?
    end
    
    confidence_param = params[:confidence_percentage]
    result = Goals::CheckInService.call(
      goal: @goal,
      current_person: current_person,
      current_company_teammate: current_company_teammate,
      confidence_percentage: confidence_param,
      confidence_reason: params[:confidence_reason],
      most_likely_target_date: params[:most_likely_target_date]
    )
    
    return_url = goal_check_in_redirect_url(params[:return_url])

    if result.ok?
      if result.value[:no_changes]
        redirect_to return_url
      elsif helpers.confidence_advance_requested?(confidence_param) && @goal.reload.progressive_can_advance?
        advance = Goals::AdvanceProgressiveAim.call(
          goal: @goal,
          current_person: current_person,
          current_teammate: current_company_teammate
        )
        if advance.ok?
          redirect_to organization_goal_path(@organization, advance.next_goal, anchor: "check-in"),
                      notice: "Hit recorded. Advanced OG3 ladder to #{advance.next_goal.progressive_current_aim&.humanize}."
        else
          redirect_to return_url,
                      notice: "Goal marked as done successfully.",
                      alert: "Could not advance OG3 ladder: #{advance.error}"
        end
      else
        notice = if result.value[:completed]
          'Goal marked as done successfully.'
        else
          I18n.t('terminology.confidence_check_saved_successfully')
        end
        notice += ' Target date updated.' if result.value[:target_date_updated]
        redirect_to return_url, notice: notice
      end
    else
      redirect_to return_url, alert: "#{I18n.t('terminology.failed_to_save_confidence_check')}: #{result.error}"
    end
  end
  
  def set_timeframe
    authorize @goal, :update?
    
    timeframe = params[:timeframe]
    
    unless %w[near_term medium_term long_term vision].include?(timeframe)
      redirect_to organization_goal_path(@organization, @goal),
                  alert: 'Invalid timeframe selected.'
      return
    end
    
    @form = GoalForm.new(@goal)
    @form.current_person = current_person
    @form.current_teammate = current_company_teammate

    goal_params = {}

    if timeframe == 'vision'
      # Convert to vision goal - only change goal_type, don't set target dates
      goal_params = {
        goal_type: 'inspirational_objective',
        title: @goal.title,
        description: @goal.description,
        privacy_level: @goal.privacy_level,
        owner_type: @goal.owner_type,
        owner_id: @goal.owner_id
      }
    else
      # Set target dates based on timeframe
      today = Date.current
      case timeframe
      when 'near_term'
        most_likely = today + 90.days
        earliest = today + 30.days
        latest = today + 120.days
      when 'medium_term'
        most_likely = today + 270.days
        earliest = today + 180.days
        latest = today + 360.days
      when 'long_term'
        most_likely = today + 3.years
        earliest = today + 2.years
        latest = today + 4.years
      end
      
      goal_params = {
        title: @goal.title,
        description: @goal.description,
        goal_type: @goal.goal_type,
        earliest_target_date: earliest,
        most_likely_target_date: most_likely,
        latest_target_date: latest,
        privacy_level: @goal.privacy_level,
        owner_type: @goal.owner_type,
        owner_id: @goal.owner_id
      }
    end
    
    if @form.validate(goal_params) && @form.save
      notice_message = case timeframe
      when 'vision'
        'Goal converted to vision successfully.'
      when 'near_term'
        'Goal set to near-term timeframe successfully.'
      when 'medium_term'
        'Goal set to medium-term timeframe successfully.'
      when 'long_term'
        'Goal set to long-term timeframe successfully.'
      end
      
      redirect_to organization_goal_path(@organization, @goal),
                  notice: notice_message
    else
      redirect_to organization_goal_path(@organization, @goal),
                  alert: "Failed to set timeframe: #{@form.errors.full_messages.join(', ')}"
    end
  end
  
  def customize_view
    authorize @organization, :show?

    @owner_keys = Goals::StructuralOwnerKeysFilter.normalize_keys(params[:owner_keys])
    @customized_owner_view = Goals::StructuralOwnerKeysFilter.customized?(@owner_keys)
    
    # Parse owner_id if it's in format "Type_ID" (e.g., "CompanyTeammate_123", "Company_456")
    if !@customized_owner_view && params[:owner_id].present? && params[:owner_id].include?('_') && params[:owner_type].blank?
      owner_type, owner_id = params[:owner_id].split('_', 2)
      params[:owner_type] = owner_type
      params[:owner_id] = owner_id
    end
    # Dropdown uses "Company" label but Goal stores owner_type as Organization
    params[:owner_type] = 'Organization' if params[:owner_type] == 'Company'
    
    # Default to logged in user if no owner is selected (and not a customized multi-owner set)
    unless @customized_owner_view || (params[:owner_type].present? && params[:owner_id].present?)
      if current_company_teammate
        params[:owner_type] = 'CompanyTeammate'
        params[:owner_id] = current_company_teammate.id.to_s
      end
    end

    @selected_structural_owner_keys = selected_structural_owner_keys_for_customize
    @structural_owner_option_groups = structural_owner_option_groups_for_customize
    
    # Load current state from params
    selected_statuses = normalized_status_filters(params)
    @current_filters = {
      timeframe: params[:timeframe],
      goal_type: params[:goal_type],
      status: selected_statuses,
      sort: params[:sort] || 'most_likely_target_date',
      direction: params[:direction] || 'asc',
      view: params[:view] || 'confidence_hierarchy',
      spotlight: params[:spotlight] || 'confidence_overview',
      owner_type: @customized_owner_view ? nil : params[:owner_type],
      owner_id: @customized_owner_view ? nil : params[:owner_id],
      owner_keys: @customized_owner_view ? @owner_keys : nil,
      show_deleted: selected_statuses.include?('archived') ? '1' : nil,
      show_completed: selected_statuses.include?('completed') ? '1' : nil
    }
    
    # Validate view style
    @current_filters[:view] = 'confidence_hierarchy' unless helpers.goal_index_view_style_valid?(@current_filters[:view])
    
    @current_sort = @current_filters[:sort]
    @current_view = @current_filters[:view]
    @current_spotlight = @current_filters[:spotlight]
    
    # Preserve current params for return URL
    return_params = params.except(:controller, :action, :page).permit!.to_h
    @return_url = organization_goals_path(@organization, return_params)
    @return_text = "Back to Goals"
    
    render layout: 'overlay'
  end
  
  def update_view
    authorize @organization, :show?

    # Build redirect URL with all view customization params
    redirect_params = params.except(:controller, :action, :authenticity_token, :_method, :commit, :organization_id).permit!.to_h.compact
    apply_structural_owner_keys_to_redirect_params!(redirect_params)

    view = redirect_params["view"].presence || redirect_params[:view].presence
    spotlight = redirect_params["spotlight"].presence || redirect_params[:spotlight].presence
    if view.present? || spotlight.present?
      goals_list_preference_service.save_all_lists!(
        view: helpers.goal_index_view_style_valid?(view) ? view.to_s : Goals::EmbeddedListPreference::DEFAULT_VIEW,
        spotlight: helpers.goal_index_spotlight_valid?(spotlight) ? spotlight.to_s : Goals::EmbeddedListPreference::DEFAULT_SPOTLIGHT
      )
    end

    redirect_to organization_goals_path(@organization, redirect_params), notice: 'View updated successfully.'
  end
  
  def bulk_update_check_ins
    authorize @organization, :show?
    
    week_start = Date.current.beginning_of_week(:monday)
    result = Goals::BulkUpdateCheckInsService.call(
      organization: @organization,
      current_person: current_person,
      goal_check_ins_params: params[:goal_check_ins] || {},
      week_start: week_start
    )
    redirect_target = bulk_update_check_ins_redirect_url
    
    if result.ok?
      if result.value[:failure_count] > 0
        redirect_to redirect_target,
                    alert: I18n.t('terminology.some_confidence_checks_failed_save',
                                   success_count: result.value[:success_count],
                                   failure_count: result.value[:failure_count])
      else
        redirect_to redirect_target,
                    notice: I18n.t('terminology.successfully_saved_confidence_checks_count',
                                   count: result.value[:success_count])
      end
    else
      redirect_to redirect_target,
                  alert: "#{I18n.t('terminology.failed_to_save_confidence_checks')}: #{result.error}"
    end
  end
  
  private

  def apply_progressive_manual_override_flag!(goal, goal_params)
    return unless goal_params.key?(:mark_outcome_fields_manual)

    if ActiveModel::Type::Boolean.new.cast(goal_params[:mark_outcome_fields_manual])
      goal.outcome_fields_manually_edited_at ||= Time.current
    else
      goal.outcome_fields_manually_edited_at = nil
    end
  end

  # Departments for goal owner dropdown: hierarchically and alphabetically (root first, then children by name).
  # Example: AAA, BBB, BBB > Sub-B1, BBB > Sub-B2, CCC, CCC > Sub-C1, DDD, EEE
  def department_goal_owner_options(company)
    result = []
    roots = Department.where(company: company).active.root_departments.ordered
    append_departments_for_goal_owners(roots, result)
    result
  end

  def append_departments_for_goal_owners(departments, result)
    departments.each do |dept|
      next unless dept.display_name.present? && dept.id.present?
      result << ["Department: #{dept.display_name}", "Department_#{dept.id}"]
      children = dept.child_departments.active.ordered
      append_departments_for_goal_owners(children, result) if children.any?
    end
  end

  def resolve_owner_for_bulk(current_teammate)
    owner_id_param = params[:owner_id].to_s
    if owner_id_param.include?('_')
      owner_type, owner_id = owner_id_param.split('_', 2)
    else
      owner_type = params[:owner_type]
      owner_id = params[:owner_id]
    end
    return current_teammate if owner_type.blank? || owner_id.blank?

    case owner_type
    when 'CompanyTeammate'
      CompanyTeammate.find_by(id: owner_id)
    when 'Organization', 'Company'
      Organization.find_by(id: owner_id)
    when 'Department'
      Department.find_by(id: owner_id)
    when 'Team'
      Team.find_by(id: owner_id)
    else
      nil
    end
  end

  def default_team_for_goal_create(teammate, company)
    return nil unless teammate && company

    Team.active.for_company(company)
        .joins(:team_members)
        .where(team_members: { company_teammate_id: teammate.id })
        .ordered
        .distinct
        .first
  end

  def default_department_for_goal_create(teammate)
    return nil unless teammate

    teammate.active_employment_tenure&.position&.title&.department
  end

  # Subject for Add New Goals chooser: explicit teammate when allowed, else current viewer.
  # Allowlist mirrors OneOnOneLinkPolicy#show? so Create goals from someone's One Thing
  # keeps that teammate as the Personal default.
  def resolve_select_create_subject_teammate(company)
    viewer = current_company_teammate
    return nil unless viewer

    requested_id = params[:for_company_teammate_id].presence
    if requested_id.blank? && params[:owner_id].to_s.start_with?('CompanyTeammate_')
      requested_id = params[:owner_id].to_s.split('_', 2).last
    end

    return viewer if requested_id.blank?

    subject = CompanyTeammate.includes(:person).find_by(id: requested_id, organization_id: company.id)
    if subject.blank?
      flash.now[:alert] = 'That teammate was not found; showing create options for you instead.'
      return viewer
    end

    return subject if allowed_select_create_subject?(viewer, subject)

    flash.now[:alert] = "You can view #{subject.person&.casual_name.presence || 'that teammate'}'s context, but not create goals as them; showing create options for you instead."
    viewer
  end

  def allowed_select_create_subject?(viewer, subject)
    viewer.can_create_personal_goals_for?(subject)
  end

  def build_owner_param_for_bulk
    return nil unless @owner
    owner_type = @owner.is_a?(CompanyTeammate) ? 'CompanyTeammate' : @owner.class.name
    "#{owner_type}_#{@owner.id}"
  end
  
  def set_goal
    # Load goal without scoping - policy will handle authorization checks
    @goal = Goal.find(params[:id])
  end

  def set_clarity_link_object!
    @clarity_link_object = @goal
  end

  def clarity_link_return_url
    organization_goal_path(@organization, @goal)
  end

  def clarity_link_object_label
    @goal.title
  end

  def clarity_link_existing_path
    link_clarity_documents_organization_goal_path(@organization, @goal)
  end

  def clarity_create_document_path
    new_organization_clarity_document_path(@organization, goal_id: @goal.id)
  end

  def load_goal_linked_clarity_preview!
    linked = @goal.clarity_documents.unarchived.ordered.includes(:owner, :blocks).to_a
    @linked_clarity_documents = linked.select { |document| policy(document).show? }
    @restricted_linked_clarity_document_count = linked.size - @linked_clarity_documents.size
    @can_link_clarity_documents = policy(@goal).show?
    @can_react_to_clarity_documents = DocumentPolicy.new(
      pundit_user,
      Document.new(organization: @organization, organization_id: @organization.id)
    ).react?
    @latest_clarity_reactions_by_document_id = DocumentReaction.latest_by_document_for(
      company_teammate: current_company_teammate,
      document_ids: @linked_clarity_documents.map(&:id)
    )
  end

  # Always return to the goal check-in anchor after submitting a check-in.
  def goal_check_in_redirect_url(return_url_param)
    base = return_url_param.presence || organization_goal_path(@organization, @goal)
    base.to_s.sub(/#.*/, '') + '#check-in'
  end

  def bulk_update_check_ins_redirect_url
    if params[:return_url].present?
      params[:return_url]
    else
      organization_goals_path(
        @organization,
        params.except(:controller, :action, :goal_check_ins, :authenticity_token, :commit, :return_url, :return_text).permit!.to_h
      )
    end
  end

  def descendant_hierarchy_ids_for(goal)
    all_ids = []
    frontier = goal.outgoing_links.pluck(:child_id).compact

    while frontier.any?
      batch_ids = frontier - all_ids
      break if batch_ids.empty?

      all_ids.concat(batch_ids)
      frontier = GoalLink.where(parent_id: batch_ids).pluck(:child_id).compact
    end

    all_ids.uniq
  end

  def load_descendant_impact_for_show!
    descendant_ids = descendant_hierarchy_ids_for(@goal)
    subtree_ids = ([@goal.id] + descendant_ids).uniq
    visible_goals = policy_scope(Goal)
      .where(id: subtree_ids, deleted_at: nil, completed_at: nil)
      .includes(:creator, :owner, :goal_check_ins)
      .to_a

    # Always include the current goal as the tree root even if completed/archived filters excluded it.
    unless visible_goals.any? { |g| g.id == @goal.id }
      visible_goals = [@goal] + visible_goals
    end

    @descendant_impact = Goals::ImpactScannerQuery.new(
      goals: visible_goals,
      current_person: current_person,
      organization: @organization
    ).call

    root = @descendant_impact[:root_goals].find { |node| node[:goal].id == @goal.id }
    @descendant_impact_root = root || {
      goal: @goal,
      children: [],
      direct_children_count: 0,
      total_descendants_count: 0,
      most_recent_check_in: @all_check_ins&.last,
      current_week_check_in: @current_check_in,
      confidence_rollup: Goals::ImpactScannerQuery::Rollup.new(
        bands: Goals::ImpactScannerQuery::BandCounts.new(high: 0, mid: 0, low: 0, no_check_in: 0),
        average_confidence: nil,
        descendant_count: 0,
        checked_in_count: 0
      )
    }
  end
  
  # Condition for the "My relevant goals" filter: company-wide (everyone_in_company)
  # goals OR goals owned by the current teammate. Active-only is applied by the caller.
  def my_relevant_goals_condition(teammate)
    company_wide = Goal.where(privacy_level: 'everyone_in_company')
    return company_wide unless teammate

    company_wide.or(Goal.where(owner_type: 'CompanyTeammate', owner_id: teammate.id))
  end

  def special_goals_owner_filter?
    @everyone_in_company_filter || @created_by_me_filter || @my_relevant_goals_filter ||
      @all_my_teams_filter || @my_department_filter || @my_employees_filter || @my_employees_hierarchy_filter
  end

  def special_goals_owner_filter_param
    return 'everyone_in_company' if @everyone_in_company_filter
    return 'created_by_me' if @created_by_me_filter
    return 'my_relevant_goals' if @my_relevant_goals_filter
    return 'all_my_teams' if @all_my_teams_filter
    return 'my_department' if @my_department_filter
    return 'my_employees' if @my_employees_filter
    return 'my_employees_hierarchy' if @my_employees_hierarchy_filter

    nil
  end

  def apply_my_employees_goals_filter!(current_teammate)
    @employee_goal_owner_ids = if @my_employees_hierarchy_filter
                                 Goals::EmployeeOwnedGoalsQuery.hierarchy_report_ids(
                                   manager: current_teammate,
                                   organization: @organization
                                 )
                               else
                                 Goals::EmployeeOwnedGoalsQuery.direct_report_ids(
                                   manager: current_teammate,
                                   organization: @organization
                                 )
                               end
    @goals = Goals::EmployeeOwnedGoalsQuery.call(
      relation: @goals,
      owner_ids: @employee_goal_owner_ids,
      viewer_person: current_person
    )
  end

  def apply_my_department_goals_filter!(current_teammate)
    @department_for_filter = default_department_for_goal_create(current_teammate)
    if @department_for_filter
      @my_department_missing = false
      @goals = Goals::RelatedToDepartmentQuery.call(relation: @goals, department: @department_for_filter)
    else
      @my_department_missing = true
      @goals = @goals.where(privacy_level: 'everyone_in_company')
      @employment_managers_for_department_warning = employment_managers_for_warning
    end
  end

  def employment_managers_for_warning
    company = @organization.root_company || @organization
    CompanyTeammate
      .where(organization: company)
      .with_employment_management
      .includes(:person)
      .sort_by { |t| (t.person&.casual_name.presence || t.person&.display_name).to_s.downcase }
      .filter_map do |teammate|
        name = teammate.person&.casual_name.presence || teammate.person&.display_name
        next if name.blank?

        {
          name: name,
          path: internal_organization_company_teammate_path(@organization, teammate)
        }
      end
  end

  def teams_for_teammate(teammate, company)
    return Team.none unless teammate && company

    Team.active.where(company: company)
        .joins(:team_members)
        .where(team_members: { company_teammate_id: teammate.id })
        .ordered
        .distinct
  end

  def apply_timeframe_filter(goals, timeframe)
    return goals unless timeframe.present?
    return goals if timeframe == 'all'
    
    case timeframe
    when 'now'
      goals.timeframe_now
    when 'next'
      goals.timeframe_next
    when 'later'
      goals.timeframe_later
    else
      goals
    end
  end
  
  def apply_goal_type_filter(goals, goal_type)
    return goals unless goal_type.present?
    return goals if goal_type == 'all' || (goal_type.is_a?(Array) && goal_type.include?('all'))
    
    # Handle array of goal types
    goal_types = goal_type.is_a?(Array) ? goal_type : [goal_type]
    goals.where(goal_type: goal_types)
  end
  
  def apply_status_filter(goals, status)
    return goals unless status.present?
    return goals if status == 'all' || (status.is_a?(Array) && status.include?('all'))
    
      # Handle array of statuses
      if status.is_a?(Array)
        # Build query for multiple statuses
        status_scope = nil
        status.each do |s|
          case s
          when 'draft'
            scope = goals.draft
          when 'active'
            scope = goals.active
          when 'completed'
            scope = goals.where.not(completed_at: nil)
          when 'archived'
            scope = goals.where.not(deleted_at: nil)
          else
            next
          end
          
          status_scope = status_scope ? status_scope.or(scope) : scope
        end
        status_scope || goals
      else
        case status
        when 'draft'
          goals.draft
        when 'active'
          goals.active
        when 'completed'
          goals.where.not(completed_at: nil)
        when 'archived'
          goals.where.not(deleted_at: nil)
        else
          goals
        end
      end
  end

  def normalized_status_filters(source_params)
    explicit_statuses = extract_status_filters(source_params[:status])
    return explicit_statuses if explicit_statuses.present?

    from_legacy = default_status_filters
    from_legacy << 'completed' if source_params[:show_completed] == '1'
    from_legacy << 'archived' if source_params[:show_deleted] == '1'
    from_legacy.uniq
  end

  def extract_status_filters(raw_status)
    raw_values = Array(raw_status).compact
    filtered = raw_values.select { |value| %w[draft active completed archived].include?(value) }
    filtered.uniq
  end

  def default_status_filters
    %w[draft active]
  end
  
  def assign_confidence_hierarchy_check_in_maps!(goals)
    relation = goals.is_a?(ActiveRecord::Relation) ? goals : Goal.where(id: Array(goals).map(&:id))
    hierarchy = Goals::HierarchyWithCheckInsQuery.new(
      goals: relation,
      current_person: current_person,
      organization: @organization,
      sort: @goal_child_sort || 'most_likely_target_date',
      direction: @goal_child_sort_direction
    ).call

    @most_recent_check_ins_by_goal = hierarchy[:most_recent_check_ins_by_goal]
    @current_week_check_ins_by_goal = hierarchy[:current_week_check_ins_by_goal]
    @can_check_in_goals = hierarchy[:can_check_in_goals]
  end

  def apply_sorting(goals, sort, direction)
    direction = direction == 'desc' ? :desc : :asc
    
    case sort
    when 'smart_sort'
      # Smart sort: by parent goal, then day of most_likely_target_date, then alphabetically by name
      # Need to load goals with parent goals and sort in Ruby
      goals_array = goals.includes(:linking_goals).to_a
      
      # Build cache of first parent goal for each goal
      parent_goals_cache = {}
      goals_array.each do |goal|
        first_parent = goal.linking_goals.sort_by(&:title).first
        parent_goals_cache[goal.id] = first_parent&.title&.downcase || ''
      end
      
      # Sort by parent goal title, then day of most_likely_target_date, then goal title
      sorted_goals = goals_array.sort_by do |goal|
        parent_goal_title = parent_goals_cache[goal.id] || ''
        date_day = goal.most_likely_target_date&.day || 99
        goal_title = goal.title&.downcase || ''
        [parent_goal_title, date_day, goal_title]
      end
      
      # Reverse if descending direction
      sorted_goals = sorted_goals.reverse if direction == :desc
      
      # Return as ActiveRecord relation with proper ordering using CASE statement
      goal_ids = sorted_goals.map(&:id)
      if goal_ids.any?
        order_clause = goal_ids.map.with_index { |id, i| "WHEN #{id} THEN #{i}" }.join(' ')
        Goal.where(id: goal_ids).order(Arel.sql("CASE goals.id #{order_clause} END"))
      else
        Goal.none
      end
    when 'most_likely_target_date'
      goals.order(most_likely_target_date: direction, title: :asc)
    when 'earliest_target_date'
      goals.order(earliest_target_date: direction)
    when 'latest_target_date'
      goals.order(latest_target_date: direction)
    when 'created_at'
      goals.order(created_at: direction)
    when 'title'
      goals.order(title: direction)
    else
      # Default to most_likely_target_date if sort is nil or unknown
      apply_sorting(goals, 'most_likely_target_date', direction)
    end
  end
  
  def available_goal_owners
    options = []
    company = @organization.root_company || @organization

    # Filter-only options (index page: view all / view mine)
    options << ["My relevant goals", "my_relevant_goals"]
    options << ["All my teams", "all_my_teams"]
    options << ["My department goals", "my_department"]
    options << ["My employees' goals", "my_employees"]
    options << ["My employees' goals (full hierarchy)", "my_employees_hierarchy"]
    if company.display_name.present?
      options << ["All goals visible to everyone at #{company.display_name}", "everyone_in_company"]
    end
    options << ["All goals created by me", "created_by_me"]

    # 1) Viewing teammate first (already ensured by ensure_teammate_matches_organization)
    current_teammate = current_company_teammate
    if current_teammate && current_person&.display_name.present?
      options << ["Teammate: #{current_person.display_name}", "CompanyTeammate_#{current_teammate.id}"]
    end

    # 2) Other teammates in the viewing manager's full hierarchy (alphabetically)
    managed_teammates = managed_teammates_in_hierarchy(company, current_teammate)
    managed_teammates.each do |teammate|
      next unless teammate.person&.display_name.present? && teammate.id.present?
      options << ["Teammate: #{teammate.person.display_name}", "CompanyTeammate_#{teammate.id}"]
    end

    # 3) Company
    if company.display_name.present? && company.id.present?
      options << ["Company: #{company.display_name}", "Company_#{company.id}"]
    end

    # 4) Departments: hierarchically and alphabetically (root first, then children alphabetically)
    options.concat(department_goal_owner_options(company))

    # Teams (department-prefixed, sorted by unfurled label)
    Team.where(company: company).includes(:department).to_a
      .sort_by { |t| t.display_name_with_department.to_s.downcase }
      .each do |t|
        next unless t.name.present? && t.id.present?

        options << ["Team: #{t.display_name_with_department}", "Team_#{t.id}"]
      end

    options.reject { |label, value| label.blank? || value.blank? || value.nil? }
  end
  helper_method :available_goal_owners

  # Value for the primary filter dropdown that matches option values (dropdown uses "Company_" but store uses Organization)
  def primary_filter_select_value
    return 'customized_view' if @customized_owner_view
    return nil if @current_filters[:owner_type].blank? || @current_filters[:owner_id].blank?
    return @current_filters[:owner_id] if @current_filters[:owner_id].to_s == 'customized_view'

    type = @current_filters[:owner_type]
    type = 'Company' if type == 'Organization'
    "#{type}_#{@current_filters[:owner_id]}"
  end
  helper_method :primary_filter_select_value

  def goals_index_path_for_owner_filter(owner_value)
    query = request.query_parameters.except(:controller, :action, :page, :owner_type, "owner_type", :owner_keys, "owner_keys")
    query = query.reject { |key, _value| key.to_s.start_with?("owner_keys") }
    organization_goals_path(@organization, query.merge(owner_id: owner_value))
  end
  helper_method :goals_index_path_for_owner_filter

  def structural_owner_option_groups_for_customize
    company = @organization.root_company || @organization
    groups = []

    if company.display_name.present? && company.id.present?
      groups << ["Company", [["Company: #{company.display_name}", "Company_#{company.id}"]]]
    end

    dept_opts = department_goal_owner_options(company)
    groups << ["Departments", dept_opts] if dept_opts.any?

    team_opts = Team.where(company: company).includes(:department).to_a
      .sort_by { |team| team.display_name_with_department.to_s.downcase }
      .filter_map do |team|
        next unless team.name.present? && team.id.present?

        ["Team: #{team.display_name_with_department}", "Team_#{team.id}"]
      end
    groups << ["Teams", team_opts] if team_opts.any?

    groups
  end
  helper_method :structural_owner_option_groups_for_customize

  def selected_structural_owner_keys_for_customize
    return @owner_keys if @owner_keys.present?

    type = params[:owner_type].presence || @current_filters&.dig(:owner_type)
    id = params[:owner_id].presence || @current_filters&.dig(:owner_id)
    return [] if type.blank? || id.blank?
    return [] if type == "CompanyTeammate"
    return [] if id.to_s.in?(%w[everyone_in_company created_by_me my_relevant_goals all_my_teams my_department my_employees my_employees_hierarchy customized_view])

    prefix = type == "Organization" ? "Company" : type
    return [] unless Goals::StructuralOwnerKeysFilter::ALLOWED_PREFIXES.include?(prefix)

    ["#{prefix}_#{id}"]
  end
  helper_method :selected_structural_owner_keys_for_customize

  def apply_structural_owner_keys_to_redirect_params!(redirect_params)
    keys = Goals::StructuralOwnerKeysFilter.normalize_keys(redirect_params["owner_keys"] || redirect_params[:owner_keys])
    redirect_params.delete("owner_keys")
    redirect_params.delete(:owner_keys)
    redirect_params.reject! { |key, _value| key.to_s.start_with?("owner_keys") }

    if keys.size > 1
      redirect_params["owner_keys"] = keys
      redirect_params.delete("owner_id")
      redirect_params.delete(:owner_id)
      redirect_params.delete("owner_type")
      redirect_params.delete(:owner_type)
    elsif keys.size == 1
      redirect_params["owner_id"] = keys.first
      redirect_params.delete("owner_type")
      redirect_params.delete(:owner_type)
    end
  end

  def goals_filter_breadcrumb_crumb
    owner_type = @current_filters[:owner_type]
    owner_id = @current_filters[:owner_id]
    return nil if owner_type.blank? || owner_id.blank?

    case owner_type
    when 'CompanyTeammate'
      teammate = CompanyTeammate.includes(:person).find_by(id: owner_id)
      return nil unless teammate

      casual_name = teammate.person&.casual_name.presence || teammate.person&.display_name
      return nil if casual_name.blank?

      {
        label: "#{casual_name} Grow by Goals",
        url: my_growth_goals_organization_company_teammate_path(@organization, teammate)
      }
    when 'Department'
      department = Department.find_by(id: owner_id)
      return nil unless department

      dept_name = department.display_name.presence || department.name
      return nil if dept_name.blank?

      { label: dept_name, url: organization_department_path(@organization, department) }
    when 'Team'
      team = Team.find_by(id: owner_id)
      return nil unless team

      team_name = team.display_name.presence || team.name
      return nil if team_name.blank?

      { label: team_name, url: organization_team_path(@organization, team) }
    end
  end
  helper_method :goals_filter_breadcrumb_crumb

  # Grouped options for index primary filter: [ [ "Filter", [ [label, value], ... ] ], [ "Teammates", ... ], ... ]
  def available_goal_owners_grouped
    company = @organization.root_company || @organization
    groups = []

    filter_opts = []
    filter_opts << ["My relevant goals", "my_relevant_goals"]
    filter_opts << ["All my teams", "all_my_teams"]
    filter_opts << ["My department goals", "my_department"]
    filter_opts << ["My employees' goals", "my_employees"]
    filter_opts << ["My employees' goals (full hierarchy)", "my_employees_hierarchy"]
    filter_opts << ["All goals visible to everyone at #{company.display_name}", "everyone_in_company"] if company.display_name.present?
    filter_opts << ["All goals created by me", "created_by_me"]
    groups << ["Filter", filter_opts] if filter_opts.any?

    teammate_opts = []
    current_teammate = current_company_teammate
    if current_teammate && current_person
      label = current_person.casual_name.presence || current_person.display_name
      teammate_opts << [label, "CompanyTeammate_#{current_teammate.id}"] if label.present?
    end
    managed_teammates = managed_teammates_in_hierarchy(company, current_teammate)
    managed_teammates.each do |teammate|
      next unless teammate.person && teammate.id.present?
      person = teammate.person
      label = person.casual_name.presence || person.display_name
      next if label.blank?
      teammate_opts << [label, "CompanyTeammate_#{teammate.id}"]
    end
    groups << ["Teammates", teammate_opts] if teammate_opts.any?

    company_opts = []
    company_opts << ["Company: #{company.display_name}", "Company_#{company.id}"] if company.display_name.present? && company.id.present?
    groups << ["Company", company_opts] if company_opts.any?

    dept_opts = department_goal_owner_options(company).map { |label, value| [label.sub(/\ADepartment:\s*/, ''), value] }
    groups << ["Departments", dept_opts] if dept_opts.any?

    team_opts = Team.where(company: company).ordered.filter_map do |t|
      next unless t.display_name.present? && t.id.present?
      [t.display_name, "Team_#{t.id}"]
    end
    groups << ["Teams", team_opts] if team_opts.any?

    groups
  end
  helper_method :available_goal_owners_grouped

  # Returns goal owners for bulk create form (excludes filter options that aren't actual owners)
  def available_goal_owners_for_bulk
    available_goal_owners.reject { |_label, value| value.in?(%w[everyone_in_company created_by_me my_relevant_goals all_my_teams my_department my_employees my_employees_hierarchy]) }
  end
  helper_method :available_goal_owners_for_bulk

  # Determines the appropriate privacy level based on owner type
  def privacy_level_for_owner(owner)
    if owner.is_a?(Organization) || owner.is_a?(Department) || owner.is_a?(Team)
      'everyone_in_company'
    else
      'only_creator_owner_and_managers'
    end
  end

  def managed_teammates_in_hierarchy(company, current_teammate)
    return [] unless current_teammate

    CompanyTeammate
      .self_and_reporting_hierarchy(current_teammate, company)
      .includes(:person)
      .where.not(id: current_teammate.id)
      .to_a
      .sort_by { |teammate| [teammate.person&.last_name.to_s.downcase, teammate.person&.first_name.to_s.downcase] }
  end
end

