class Organizations::TeamsController < Organizations::OrganizationNamespaceBaseController
  include ProfileImageParams
  include ClarityLibraryObjectLinking
  include Organizations::AssignsEmbeddedGoalsList

  before_action :require_authentication
  before_action :set_team, only: [
    :show, :edit, :update, :archive, :quick_view,
    :manage_members, :update_members,
    :manage_assignment_needs, :update_assignment_needs,
    :manage_primary_outcomes, :update_primary_outcomes,
    :manage_maintained_objects, :update_maintained_objects,
    :choose_clarity_document, :link_clarity_documents
  ]

  rescue_from ActiveRecord::RecordNotFound, with: :record_not_found

  def index
    authorize @organization, :show?
    load_teams_index
  end

  def quick_view
    authorize @team, :show?
    @can_view_goals = policy(@organization).view_goals?
    load_quick_view_team!(@team)
    unless turbo_frame_request?
      redirect_to organization_teams_path(@organization, view: "quick_view", team: @team.id)
      return
    end
  end

  def customize_view
    authorize @organization, :show?
    load_teams_index
    return_params = params.except(:controller, :action, :page).permit!.to_h
    @return_url = organization_teams_path(@organization, return_params)
    @return_text = "Back to Teams"
    render layout: "overlay"
  end

  def update_view
    authorize @organization, :show?
    redirect_params = {}
    redirect_params[:member_of] = "me" if params[:member_of].to_s == "me"
    team_type_filter = Teams::TeamTypeFilter.from_customize_params(params)
    redirect_params[:team_types] = team_type_filter.query_param if team_type_filter.query_param
    redirect_params[:view] = Teams::IndexQuery.normalize(params[:view], Teams::IndexQuery::VIEW_STYLES, Teams::IndexQuery::DEFAULT_VIEW_STYLE)
    redirect_params[:sort] = Teams::IndexQuery.normalize(params[:sort], Teams::IndexQuery::SORTS, Teams::IndexQuery::DEFAULT_SORT)
    redirect_params[:direction] = Teams::IndexQuery.normalize(params[:direction], Teams::IndexQuery::DIRECTIONS, Teams::IndexQuery::DEFAULT_DIRECTION)
    redirect_params[:spotlight] = Teams::IndexQuery.normalize(params[:spotlight], Teams::IndexQuery::SPOTLIGHTS, Teams::IndexQuery::DEFAULT_SPOTLIGHT)
    redirect_to organization_teams_path(@organization, redirect_params)
  end

  def show
    authorize @team, :show?
    @team_members = @team.team_members.includes(company_teammate: :person).order('people.last_name, people.first_name')
    @team.huddles.preload(:huddle_participants).load
    team_teammate_ids = @team_members.pluck(:company_teammate_id)

    @team_observee_kudos = if team_teammate_ids.any?
      visibility_query = ObservationVisibilityQuery.new(current_person, @organization)
      visibility_query.visible_observations
                      .where(deleted_at: nil)
                      .kudos_observations
                      .where('observed_at >= ?', 14.days.ago)
                      .joins(:observees)
                      .where(observees: { teammate_id: team_teammate_ids })
                      .includes(:observer, { observed_teammates: :person }, :observation_ratings)
                      .order(observed_at: :desc)
                      .distinct
    else
      Observation.none
    end

    @assignment_roster = ::Teams::AssignmentRoster.new(@team)
    @primary_outcomes = @team.team_primary_outcomes.ordered.includes(assignment_outcome: :assignment)

    @team_goals = if policy(company).view_goals?
                    policy_scope(Goal)
                      .where(owner_type: 'Team', owner_id: @team.id)
                      .incomplete_unarchived
                      .order(:title)
                  else
                    Goal.none
                  end
    redirected = assign_embedded_goals_list!(
      goals: @team_goals,
      surface: :team,
      object: @team,
      redirect_path: organization_team_path(@organization, @team)
    )
    return if redirected

    @teams_by_department_for_switcher = TeamsByDepartmentForSwitcher.call(
      scope: policy_scope(Team).where(company: @organization)
    )

    load_team_ownership_sections
  end

  def new
    @team = Team.new(company: @organization)
    if params[:department_id].present?
      dept = Department.for_company(@organization).active.find_by(id: params[:department_id])
      @team.department = dept if dept
    end
    authorize @team, :create?
    @departments = Department.for_company(@organization).active.ordered.sort_by(&:display_name)
  end

  def create
    @team = Team.new(team_params.except(:remove_profile_image))
    @team.company = @organization
    authorize @team, :create?

    if @team.save
      redirect_to organization_teams_path(@organization), notice: 'Team was successfully created.'
    else
      @departments = Department.for_company(@organization).active.ordered.sort_by(&:display_name)
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    authorize @team, :update?
    @departments = Department.for_company(@organization).active.ordered.sort_by(&:display_name)
    load_slack_channels_for_team_edit
  end

  def update
    authorize @team, :update?

    update_params = team_params.dup
    apply_profile_image_param!(@team, update_params)

    if @team.update(update_params)
      redirect_to organization_team_path(@organization, @team), notice: 'Team was successfully updated.'
    else
      @departments = Department.for_company(@organization).active.ordered.sort_by(&:display_name)
      load_slack_channels_for_team_edit
      render :edit, status: :unprocessable_entity
    end
  end

  def archive
    authorize @team, :archive?

    @team.soft_delete!
    redirect_to organization_teams_path(@organization), notice: 'Team was successfully archived.'
  end

  def manage_members
    authorize @team, :update?

    # Get all active employees from the company
    @teammates = @organization.teammates
      .joins(:person)
      .includes(:person, employment_tenures: { position: { title: :department } })
      .merge(CompanyTeammate.employed)
      .order(Arel.sql('people.last_name, COALESCE(people.preferred_name, people.first_name)'))

    # Preload member IDs to avoid N+1 (exists? per teammate in view)
    @member_teammate_ids = @team.team_members.pluck(:company_teammate_id).to_set

    @return_url = params[:return_url] || organization_team_path(@organization, @team)
    @return_text = params[:return_text] || 'Back'
  end

  def update_members
    authorize @team, :update?
    
    teammate_ids = params[:teammate_ids] || []
    teammate_ids = teammate_ids.reject(&:blank?).map(&:to_i)
    
    # Get current member teammate IDs
    current_member_ids = @team.team_members.pluck(:company_teammate_id)
    
    # Determine which members to add and which to remove
    members_to_add = teammate_ids - current_member_ids
    members_to_remove = current_member_ids - teammate_ids
    
    # Remove members that are no longer selected
    removed_count = @team.team_members.where(company_teammate_id: members_to_remove).destroy_all.count
    
    # Add new members
    added_count = 0
    members_to_add.each do |teammate_id|
      unless @team.team_members.exists?(company_teammate_id: teammate_id)
        @team.team_members.create!(company_teammate_id: teammate_id)
        added_count += 1
      end
    end
    
    # Build success message
    notice = if added_count > 0 && removed_count > 0
               "Added #{added_count} member(s) and removed #{removed_count} member(s)"
             elsif added_count > 0
               "Added #{added_count} member(s)"
             elsif removed_count > 0
               "Removed #{removed_count} member(s)"
             else
               "No changes made"
             end
    
    redirect_to organization_team_path(@organization, @team), notice: notice
  end

  def manage_assignment_needs
    authorize @team, :update?

    @assignments = @organization.assignments.unarchived
      .includes(:department)
      .to_a
      .sort_by { |assignment|
        dept_key = assignment.department ? [1, assignment.department.display_name.to_s.downcase] : [0, ""]
        [dept_key, assignment.title.to_s.downcase]
      }
    @need_types_by_assignment_id = @team.team_assignment_needs.pluck(:assignment_id, :need_type).to_h
  end

  def update_assignment_needs
    authorize @team, :update?

    raw_need_types = params[:need_types].presence&.to_unsafe_h || {}
    need_types_by_assignment_id = raw_need_types.each_with_object({}) do |(assignment_id, need_type), hash|
      next if need_type.blank?

      hash[assignment_id.to_i] = need_type
    end

    ::Teams::AssignmentNeedsSync.new(team: @team, need_types_by_assignment_id: need_types_by_assignment_id).call

    redirect_to organization_team_path(@organization, @team), notice: "Team assignment needs were updated."
  end

  def manage_primary_outcomes
    authorize @team, :update?

    @candidate_rows = ::Teams::PrimaryOutcomeCandidates.new(@team).rows
    @has_selectable_outcomes = @candidate_rows.any? { |row| row.outcomes.any? }
    @selected_outcome_ids = @team.team_primary_outcomes.pluck(:assignment_outcome_id).to_set
  end

  def update_primary_outcomes
    authorize @team, :update?

    outcome_ids = Array(params[:assignment_outcome_ids]).reject(&:blank?).map(&:to_i)
    ::Teams::PrimaryOutcomesSync.new(team: @team, assignment_outcome_ids: outcome_ids).call

    redirect_to organization_team_path(@organization, @team), notice: "Team primary outcomes were updated."
  end

  def manage_maintained_objects
    authorize @team, :update?
    load_maintained_objects_form
  end

  def update_maintained_objects
    authorize @team, :update?

    unless can_manage_team_maintained_objects?
      redirect_to organization_team_path(@organization, @team),
                  alert: "You do not have permission to change MAAP objects this team maintains."
      return
    end

    ::Teams::SetMaintainedObjects.new(
      team: @team,
      actor: current_company_teammate,
      assignment_ids: params[:assignment_ids],
      position_ids: params[:position_ids],
      ability_ids: params[:ability_ids],
      unrestricted: unrestricted_maintainer_admin?
    ).call

    redirect_to organization_team_path(@organization, @team),
                notice: "MAAP objects this team maintains were updated."
  end

  private

  def load_teams_index
    result = Teams::IndexQuery.call(
      organization: @organization,
      params: params,
      current_teammate: current_company_teammate,
      current_person: current_person
    )
    @teams = result.teams
    @teams_by_department = result.teams_by_department
    @view_style = result.view_style
    @sort = result.sort
    @direction = result.direction
    @current_spotlight = result.spotlight
    @my_teams_filter = result.member_of_me
    @team_types_filter = result.team_types
    @team_type_filter = result.team_type_filter
    @confidence_by_team_id = result.confidence_by_team_id
    @style_data_by_team_id = result.style_data_by_team_id
    @spotlight_stats = result.spotlight_stats
    @can_view_goals = policy(@organization).view_goals?
    @can_create_goals = policy(Goal).create?
    @department_stats = {}
    @teams_by_department.each do |dept, list|
      @department_stats[dept] = { teams_count: list.size }
    end

    if teams_index_quick_view?(@view_style)
      @teams_department_tree = Organizations::DepartmentGroupedTree.build(@teams)
      @quick_view_team = load_quick_view_team
      load_quick_view_team!(@quick_view_team) if @quick_view_team
    end
  end

  def teams_index_quick_view?(view)
    view.to_s == "quick_view"
  end

  def load_quick_view_team
    selected_id = params[:team].presence
    return if selected_id.blank?

    @teams.find { |team| team.id.to_s == selected_id.to_s }
  end

  def load_quick_view_team!(team)
    @quick_view_team = team
    @quick_view_members = team.team_members.includes(company_teammate: :person).sort_by do |member|
      person = member.company_teammate&.person
      [person&.last_name.to_s.downcase, person&.preferred_name.presence || person&.first_name.to_s]
    end
    @quick_view_primary_outcomes = team.team_primary_outcomes.ordered.includes(assignment_outcome: :assignment)
    @quick_view_goals = if policy(company).view_goals?
                          goals = Array(@confidence_by_team_id&.dig(team.id, :goals))
                          if goals.blank? && @confidence_by_team_id.blank?
                            goals = EngagementHealth::GoalConfidence.scorable_goals_for_owners(
                              owner_type: "Team",
                              owner_ids: [team.id]
                            ).to_a
                          end
                          goals.sort_by { |goal| goal.title.to_s.downcase }
                        else
                          []
                        end
  end

  def set_team
    # Extract ID from params (handles both "123" and "123-name" formats)
    id_from_params = params[:id].to_s.split('-').first.to_i
    return if id_from_params.zero?

    @team = Team.for_company(@organization).active.includes(:department).find(id_from_params)
  rescue ActiveRecord::RecordNotFound
    raise ActiveRecord::RecordNotFound
  end

  def team_params
    permitted = [ :name, :huddle_channel_id, :department_id, :profile_image, :remove_profile_image ]
    permitted << :team_type if can_set_team_type?
    params.require(:team).permit(*permitted)
  end

  def can_set_team_type?
    return true if current_person&.admin? || current_person&.og_admin?
    return true if current_company_teammate&.can_manage_departments_and_teams?
    return true if current_company_teammate&.can_manage_maap?

    false
  end

  def unrestricted_maintainer_admin?
    return true if current_person&.admin? || current_person&.og_admin?

    current_company_teammate&.can_manage_maap?
  end

  def can_manage_team_maintained_objects?
    # Same grain as object maintainer management: MAAP/admin (plus dept/teams managers for team cockpit).
    return true if unrestricted_maintainer_admin?
    return true if current_company_teammate&.can_manage_departments_and_teams?

    false
  end

  def load_team_ownership_sections
    memberships = @team.object_maintainerships.includes(:maintainable).to_a
    @maintained_assignments = memberships.select { |m| m.maintainable_type == "Assignment" }.map(&:maintainable).compact.sort_by { |a| a.title.to_s.downcase }
    @maintained_positions = memberships.select { |m| m.maintainable_type == "Position" }.map(&:maintainable).compact
    @maintained_abilities = memberships.select { |m| m.maintainable_type == "Ability" }.map(&:maintainable).compact.sort_by { |a| a.display_name.to_s.downcase }
    owned_clarity = Document.for_organization(@organization)
      .where(owner_type: "Team", owner_id: @team.id)
      .unarchived
      .ordered
      .to_a
    linked_clarity = @team.clarity_documents.unarchived.ordered.includes(:owner, :blocks).to_a
    @owned_clarity_documents = owned_clarity.select { |document| policy(document).show? }
    @linked_clarity_documents = linked_clarity.select { |document| policy(document).show? }
    @restricted_owned_clarity_document_count = owned_clarity.size - @owned_clarity_documents.size
    @restricted_linked_clarity_document_count = linked_clarity.size - @linked_clarity_documents.size
    @can_link_clarity_documents = policy(@team).show?
    @can_create_clarity_documents = DocumentPolicy.new(
      pundit_user,
      Document.new(organization: @organization)
    ).create?
    @can_react_to_clarity_documents = DocumentPolicy.new(
      pundit_user,
      Document.new(organization: @organization, organization_id: @organization.id)
    ).react?
    @latest_clarity_reactions_by_document_id = DocumentReaction.latest_by_document_for(
      company_teammate: current_company_teammate,
      document_ids: (@linked_clarity_documents + @owned_clarity_documents).map(&:id)
    )
    @can_manage_team_maintained_objects = can_manage_team_maintained_objects?
  end

  def load_maintained_objects_form
    load_team_ownership_sections
    @candidate_assignments = @organization.assignments.unarchived.includes(:department).order(:title)
    @candidate_abilities = @organization.abilities.unarchived.order(:name)
    @candidate_positions = Position.joins(:title).where(titles: { company_id: @organization.id }).includes(:title).order("titles.external_title")
    @selected_assignment_ids = @maintained_assignments.map(&:id).to_set
    @selected_position_ids = @maintained_positions.map(&:id).to_set
    @selected_ability_ids = @maintained_abilities.map(&:id).to_set
  end

  def load_slack_channels_for_team_edit
    @slack_config = @organization.calculated_slack_config
    if @slack_config&.configured?
      @slack_channels = @organization.third_party_objects.slack_channels.order(:display_name)
      # Channel third_party_ids already used as huddle_channel by other teams (excluding current)
      used_channel_ids = @organization.teams
        .active
        .where.not(id: @team.id)
        .joins(third_party_object_associations: :third_party_object)
        .where(third_party_object_associations: { association_type: 'huddle_channel' })
        .pluck('third_party_objects.third_party_id')
      @huddle_channel_ids_used_by_other_teams = used_channel_ids.to_set
    else
      @slack_channels = []
      @huddle_channel_ids_used_by_other_teams = Set.new
    end
  end

  def require_authentication
    unless current_person
      redirect_unauthenticated_to_login!(message: 'Please log in to access teams.', flash_key: :alert)
    end
  end

  def record_not_found
    render file: Rails.root.join('public', '404.html'), status: :not_found, layout: false
  end

  def set_clarity_link_object!
    @clarity_link_object = @team
  end

  def clarity_link_return_url
    organization_team_path(@organization, @team)
  end

  def clarity_link_object_label
    @team.name
  end

  def clarity_link_existing_path
    link_clarity_documents_organization_team_path(@organization, @team)
  end

  def clarity_create_document_path
    new_organization_clarity_document_path(@organization, team_id: @team.id)
  end
end
