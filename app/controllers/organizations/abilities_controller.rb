class Organizations::AbilitiesController < Organizations::OrganizationNamespaceBaseController
  include AssignsPublicKudosRateableCard
  include Organizations::AssociableGoalManagement
  include ClarityLibraryObjectLinking

  before_action :authenticate_person!
  before_action :set_ability, only: [:show, :edit, :update, :destroy, :archive, :execute_archive, :restore, :choose_manage_goals, :manage_goals, :associate_existing_goals, :choose_clarity_document, :link_clarity_documents, :quick_view]

  after_action :verify_authorized
  after_action :verify_policy_scoped, only: :index

  def index
    authorize @organization, :view_abilities?
    query = AbilitiesQuery.new(
      @organization,
      params,
      current_teammate: current_company_teammate,
      policy_scope: policy_scope(Ability)
    )
    @abilities = query.call.includes(:department)

    # Group abilities by department (nil = "No Department"), sorted like assignments index
    abilities_array = @abilities.to_a
    grouped = abilities_array.group_by(&:department)
    @abilities_by_department = grouped.sort_by { |dept, _| dept ? [1, dept.display_name] : [0, ""] }.to_h
    @abilities_by_department.transform_values! { |list| list.sort_by(&:name) }
    @department_stats = {}
    @abilities_by_department.each do |dept, list|
      @department_stats[dept] = { abilities_count: list.size }
    end

    @current_spotlight = query.current_spotlight
    @current_sort = query.current_sort_field
    @current_direction = query.current_direction
    @current_view = query.current_view
    @current_attained = query.current_attained
    @current_required_for = query.current_required_for
    @current_filters = query.current_filters.merge(
      sort: @current_sort,
      direction: @current_direction,
      view: @current_view,
      spotlight: @current_spotlight
    )
    @current_show_archived = query.show_archived?

    if @current_view == "quick_view"
      @quick_view_ability = load_quick_view_ability(abilities_array)
      @abilities_department_tree = Organizations::DepartmentGroupedTree.build(abilities_array)
    end

    if @current_spotlight == "by_department"
      @spotlight_stats = calculate_abilities_by_department_stats(abilities_array)
    end
  end

  def quick_view
    authorize @ability, :show?
    unless turbo_frame_request?
      redirect_to organization_abilities_path(@organization, view: "quick_view", ability: @ability.id)
      return
    end
  end

  def show
    authorize @ability

    @ability_clarity_run = @ability.latest_ability_clarity_consultation

    milestone_scope = @ability.teammate_milestones
      .joins(:company_teammate)
      .where(teammates: { organization_id: @ability.company_id })
      .where.not(teammates: { first_employed_at: nil })
      .where(teammates: { last_terminated_at: nil })
      .includes(company_teammate: :person)
    @teammate_milestone_rows = milestone_scope.to_a
      .group_by(&:teammate_id)
      .values
      .map { |records| records.max_by { |r| [r.milestone_level, r.attained_at || Date.new(1900, 1, 1)] } }
      .sort_by { |m| m.company_teammate.person.casual_name.to_s.downcase }

    @milestone_level_counts = { 5 => 0, 4 => 0, 3 => 0, 2 => 0, 1 => 0 }
    @teammate_milestone_rows.each { |m| @milestone_level_counts[m.milestone_level] += 1 if @milestone_level_counts.key?(m.milestone_level) }

    @top_milestone_holders = @teammate_milestone_rows
      .sort_by { |m| [-m.milestone_level, -(m.attained_at&.to_time&.to_i || 0), m.company_teammate.person.casual_name.to_s.downcase] }
      .first(3)
    top_ids = @top_milestone_holders.map(&:teammate_id).to_set
    @recent_milestone_holders = @teammate_milestone_rows
      .reject { |m| top_ids.include?(m.teammate_id) }
      .sort_by { |m| [-(m.attained_at&.to_time&.to_i || 0), -m.milestone_level, m.company_teammate.person.casual_name.to_s.downcase] }
      .first(3)

    @first_rating_alignment = Abilities::FirstRatingAlignmentQuery.call(ability: @ability)

    assign_public_kudos_for_rateable_card!(
      organization: @organization,
      rateable_type: "Ability",
      rateable_id: @ability.id,
      rateable_display_name: @ability.display_name
    )

    load_ability_linked_clarity_preview!

    render layout: determine_layout
  end

  def new
    @ability = Ability.new(company: company)
    # Prefill default milestone descriptions for the form (not persisted until save)
    (1..5).each do |level|
      @ability.send("milestone_#{level}_description=", Ability.default_milestone_description(level))
    end
    @ability_decorator = AbilityDecorator.new(@ability)
    @form = AbilityForm.new(@ability)
    @form.current_person = current_person
    @departments = Department.for_company(company).active.ordered.sort_by(&:display_name)
    authorize @ability
  end

  def create
    # Always authorize first
    authorize Ability.new(company: company)
    
    # Reform handles validation and parameter extraction
    # Handle case where no ability parameters are provided
    ability_params = params[:ability] || {}
    
    @form = AbilityForm.new(Ability.new(company: company))
    @form.current_person = current_person
    @departments = Department.for_company(company).active.ordered.sort_by(&:display_name)
    
    # Set flag for empty form data validation
    @form.instance_variable_set(:@form_data_empty, ability_params.empty?)
    
    if @form.validate(ability_params) && @form.save
      redirect_to organization_ability_path(@organization, @form.model), 
                  notice: 'Ability was successfully created.'
    else
      @ability_decorator = AbilityDecorator.new(@form.model)
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @ability_decorator = AbilityDecorator.new(@ability)
    # Prefill milestone descriptions when all five are blank (for display only; not persisted until save)
    if (1..5).all? { |level| @ability.send("milestone_#{level}_description").blank? }
      (1..5).each do |level|
        @ability.send("milestone_#{level}_description=", Ability.default_milestone_description(level))
      end
    end
    @form = AbilityForm.new(@ability)
    @form.current_person = current_person
    @departments = Department.for_company(company).active.ordered.sort_by(&:display_name)
    authorize @ability
  end

  def update
    # Always authorize first
    authorize @ability
    
    @ability_decorator = AbilityDecorator.new(@ability)
    @form = AbilityForm.new(@ability)
    @form.current_person = current_person
    @departments = Department.for_company(company).active.ordered.sort_by(&:display_name)
    
    # Reform handles validation and parameter extraction
    # Handle case where no ability parameters are provided
    ability_params = params[:ability] || {}
    
    # Set flag for empty form data validation
    @form.instance_variable_set(:@form_data_empty, ability_params.empty?)
    
    if @form.validate(ability_params) && @form.save
      redirect_to organization_ability_path(@organization, @form.model), 
                  notice: 'Ability was successfully updated.'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    authorize @ability
    
    @ability.destroy
    redirect_to organization_abilities_path(@organization), notice: 'Ability was successfully deleted.'
  end

  def customize_view
    authorize @organization, :show?
    query = AbilitiesQuery.new(
      @organization,
      params,
      current_teammate: current_company_teammate,
      policy_scope: policy_scope(Ability)
    )
    @current_filters = query.current_filters
    @current_sort = query.current_sort_field
    @current_direction = query.current_direction
    @current_view = query.current_view
    @current_spotlight = query.current_spotlight
    @current_attained = query.current_attained
    @current_required_for = query.current_required_for
    @current_show_archived = query.show_archived?
    @departments = Department.for_company(company).active.ordered.sort_by(&:display_name)

    return_params = params.except(:controller, :action, :page).permit!.to_h
    @return_url = organization_abilities_path(@organization, return_params)
    @return_text = "Back to Abilities"

    render layout: "overlay"
  end

  def update_view
    authorize @organization, :show?
    redirect_params = params.except(:controller, :action, :utf8, :_method, :commit).permit!.to_h
    redirect_params[:show_archived] = params[:show_archived] if params[:show_archived].present?
    redirect_params.delete("attained") unless redirect_params["attained"].to_s == "me"
    redirect_params.delete("required_for") unless redirect_params["required_for"].to_s.in?(%w[current current_and_future])
    redirect_to organization_abilities_path(@organization, redirect_params)
  end

  def archive
    authorize @ability, :archive?
    @position_abilities = @ability.position_abilities.includes(position: :title)
    @assignment_abilities = @ability.assignment_abilities.includes(assignment: :company)
    @position_abilities_count = @position_abilities.size
    @assignment_abilities_count = @assignment_abilities.size
    @archivable = @ability.archivable?
    render layout: determine_layout
  end

  def execute_archive
    authorize @ability, :archive?
    unless @ability.archivable?
      redirect_to archive_organization_ability_path(@organization, @ability),
                  alert: 'Cannot archive: remove this ability from all positions and assignments first.'
      return
    end
    @ability.archive!
    redirect_to organization_ability_path(@organization, @ability), notice: 'Ability was successfully archived.'
  end

  def restore
    authorize @ability, :restore?
    @ability.restore!
    redirect_to organization_ability_path(@organization, @ability), notice: 'Ability was successfully restored.'
  end

  private

  def set_ability
    @ability = Ability.where(company: @organization).includes(:department).find(params[:id])
  end

  def load_quick_view_ability(abilities_array)
    selected_id = params[:ability].presence
    return if selected_id.blank?

    abilities_array.find { |ability| ability.id.to_s == selected_id.to_s }
  end

  def set_clarity_link_object!
    @clarity_link_object = @ability
  end

  def clarity_link_return_url
    organization_ability_path(@organization, @ability)
  end

  def clarity_link_object_label
    @ability.name
  end

  def clarity_link_existing_path
    link_clarity_documents_organization_ability_path(@organization, @ability)
  end

  def clarity_create_document_path
    new_organization_clarity_document_path(@organization, ability_id: @ability.id)
  end

  def load_ability_linked_clarity_preview!
    linked = @ability.clarity_documents.unarchived.ordered.includes(:owner, :blocks).to_a
    @linked_clarity_documents = linked.select { |document| policy(document).show? }
    @restricted_linked_clarity_document_count = linked.size - @linked_clarity_documents.size
    @can_link_clarity_documents = policy(@ability).show?
    @can_react_to_clarity_documents = DocumentPolicy.new(
      pundit_user,
      Document.new(organization: @organization, organization_id: @organization.id)
    ).react?
    @latest_clarity_reactions_by_document_id = DocumentReaction.latest_by_document_for(
      company_teammate: current_company_teammate,
      document_ids: @linked_clarity_documents.map(&:id)
    )
  end

  def associable_for_goal_management
    @ability
  end

  def calculate_abilities_by_department_stats(abilities)
    by_dept = abilities.group_by(&:department)
    stats = {}
    by_dept.each do |dept, list|
      key = dept&.id || :none
      stats[key] = {
        department: dept,
        display_name: dept ? dept.display_name : 'No Department',
        count: list.size
      }
    end
    {
      total_abilities: abilities.size,
      total_departments: by_dept.size,
      departments: stats
    }
  end
end
