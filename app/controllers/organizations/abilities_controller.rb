class Organizations::AbilitiesController < Organizations::OrganizationNamespaceBaseController
  include AssignsPublicKudosRateableCard
  include Organizations::AssociableGoalManagement
  include ClarityLibraryObjectLinking

  before_action :authenticate_person!
  before_action :set_ability, only: [:show, :edit, :update, :destroy, :archive, :execute_archive, :restore, :choose_manage_goals, :manage_goals, :associate_existing_goals, :choose_clarity_document, :link_clarity_documents]

  after_action :verify_authorized
  after_action :verify_policy_scoped, only: :index

  def index
    authorize @organization, :view_abilities?
    scope = policy_scope(Ability).for_company(@organization).includes(:department)
    scope = scope.unarchived unless params[:show_archived].to_s == '1'
    @abilities = scope
    
    # Apply filters
    @abilities = @abilities.where("abilities.name ILIKE ?", "%#{params[:name]}%") if params[:name].present?
    
    # Filter by department
    if params[:department_id].present?
      if params[:department_id] == 'none'
        @abilities = @abilities.where(department_id: nil)
      else
        @abilities = @abilities.where(department_id: params[:department_id])
      end
    end
    
    if params[:milestone_status].present?
      milestone_statuses = Array(params[:milestone_status])
      if milestone_statuses.include?('with_milestones')
        @abilities = @abilities.joins(:teammate_milestones).distinct
      elsif milestone_statuses.include?('without_milestones')
        @abilities = @abilities.left_joins(:teammate_milestones).where(teammate_milestones: { id: nil })
      elsif milestone_statuses.include?('high_activity')
        @abilities = @abilities.joins(:teammate_milestones).group('abilities.id').having('COUNT(teammate_milestones.id) > 5')
      end
    end
    
    # Filter by major version (using SQL LIKE for efficiency)
    if params[:major_version].present?
      major_version = params[:major_version].to_i
      @abilities = @abilities.where("semantic_version LIKE ?", "#{major_version}.%")
    end
    
    # Apply sorting (default department_and_name for grouped-by-department style)
    case params[:sort]
    when 'name'
      @abilities = @abilities.order('abilities.name')
    when 'department_and_name'
      @abilities = @abilities.left_joins(:department).order(Arel.sql("COALESCE(departments.name, '')"), Arel.sql("abilities.name"))
    when 'milestones'
      @abilities = @abilities.left_joins(:teammate_milestones).group('abilities.id').order('COUNT(teammate_milestones.id) DESC')
    when 'milestones_desc'
      @abilities = @abilities.left_joins(:teammate_milestones).group('abilities.id').order('COUNT(teammate_milestones.id) ASC')
    when 'created_at'
      @abilities = @abilities.order(created_at: :desc)
    when 'created_at_asc'
      @abilities = @abilities.order(created_at: :asc)
    when 'version'
      @abilities = @abilities.order(:semantic_version)
    else
      # Default: sort by department then name (for grouped-by-department view)
      @abilities = @abilities.left_joins(:department).order(Arel.sql("COALESCE(departments.name, '')"), Arel.sql("abilities.name"))
    end
    
    # Apply direction if specified
    if params[:direction] == 'desc' && params[:sort] == 'name'
      @abilities = @abilities.order(Arel.sql("abilities.name DESC"))
    end
    
    # Group abilities by department (nil = "No Department"), sorted like assignments index
    abilities_array = @abilities.to_a
    grouped = abilities_array.group_by(&:department)
    @abilities_by_department = grouped.sort_by { |dept, _| dept ? [1, dept.display_name] : [0, ''] }.to_h
    @abilities_by_department.transform_values! { |list| list.sort_by(&:name) }
    @department_stats = {}
    @abilities_by_department.each do |dept, list|
      @department_stats[dept] = { abilities_count: list.size }
    end
    
    # Current filters, sort, view, spotlight for display (default spotlight: by_department)
    @current_spotlight = params[:spotlight].presence || 'by_department'
    @current_sort = params[:sort].presence || 'department_and_name'
    @current_view = params[:view].presence || 'table'
    @current_filters = {
      name: params[:name],
      department_id: params[:department_id],
      milestone_status: params[:milestone_status],
      major_version: params[:major_version],
      sort: @current_sort,
      direction: params[:direction],
      view: @current_view,
      spotlight: @current_spotlight,
      show_archived: params[:show_archived].to_s == '1'
    }
    @current_show_archived = @current_filters[:show_archived]
    
    # Spotlight stats for by_department
    if @current_spotlight == 'by_department'
      @spotlight_stats = calculate_abilities_by_department_stats(abilities_array)
    end
  end

  def show
    authorize @ability

    @ability_clarity_run = @ability.latest_ability_clarity_consultation

    milestone_scope = @ability.teammate_milestones
      .joins(:company_teammate)
      .where(teammates: { organization_id: @ability.company_id })
      .includes(company_teammate: :person)
    @teammate_milestone_rows = milestone_scope.to_a
      .group_by(&:teammate_id)
      .values
      .map { |records| records.max_by(&:milestone_level) }
      .sort_by { |m| m.company_teammate.person.casual_name.to_s.downcase }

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
    @current_filters = {
      name: params[:name],
      category: params[:category],
      milestone_status: params[:milestone_status],
      major_version: params[:major_version],
      department_id: params[:department_id],
      sort: params[:sort] || 'department_and_name',
      direction: params[:direction] || 'asc',
      view: params[:view] || 'table',
      spotlight: params[:spotlight] || 'by_department',
      show_archived: params[:show_archived].to_s == '1'
    }
    @current_sort = @current_filters[:sort]
    @current_view = @current_filters[:view]
    @current_spotlight = @current_filters[:spotlight]
    @current_show_archived = @current_filters[:show_archived]
    @departments = Department.for_company(company).active.ordered.sort_by(&:display_name)
    
    # Preserve current params for return URL
    return_params = params.except(:controller, :action, :page).permit!.to_h
    @return_url = organization_abilities_path(@organization, return_params)
    @return_text = "Back to Abilities"
    
    render layout: 'overlay'
  end

  def update_view
    authorize @organization, :show?
    redirect_params = params.except(:controller, :action, :utf8, :_method, :commit).permit!.to_h
    redirect_params[:show_archived] = params[:show_archived] if params[:show_archived].present?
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
