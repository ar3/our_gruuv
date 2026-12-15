class Organizations::AssignmentsController < ApplicationController
  include PreloadsObservationRateables
  include AssignsPublicKudosRateableCard
  include Organizations::AssociableGoalManagement
  include ClarityLibraryObjectLinking

  before_action :authenticate_person!
  before_action :set_organization
  before_action :set_assignment, only: [:show, :edit, :update, :destroy, :archive, :execute_archive, :bulk_remove_from_positions, :bulk_close_assignment_tenures, :restore, :refresh_expectation_alignment_score, :choose_manage_goals, :manage_goals, :associate_existing_goals, :choose_clarity_document, :link_clarity_documents, :quick_view]

  after_action :verify_authorized
  after_action :verify_policy_scoped, only: :index

  def index
    authorize @organization, :view_assignments?
    
    # Use query object for filtering and sorting
    query = AssignmentsQuery.new(
      @organization,
      params,
      current_person: current_person,
      current_teammate: current_company_teammate,
      policy_scope: policy_scope(Assignment)
    )

    # Eager-load associations used by index view to avoid N+1 (abilities / assignment_abilities)
    @assignments = query.call.includes(
      :department,
      assignment_abilities: :ability,
      position_assignments: { position: [:title, :position_level] }
    )

    # Group assignments by department for section headers (nil = "No Department")
    assignments_array = @assignments.to_a
    grouped = assignments_array.group_by(&:department)
    @assignments_by_department = grouped.sort_by { |dept, _| dept ? [1, dept.display_name] : [0, ''] }.to_h
    @department_stats = {}
    @assignments_by_department.each do |department, list|
      @department_stats[department] = { assignments_count: list.size }
    end

    # Set current filters, sort, view, and spotlight for view
    @current_filters = query.current_filters
    @current_sort = query.current_sort_field
    @current_direction = query.current_direction
    @current_membership = query.current_membership
    @current_view = query.current_view
    @current_spotlight = query.current_spotlight
    if @current_view == "quick_view"
      @quick_view_assignment = load_quick_view_assignment(assignments_array)
      @assignments_department_tree = Assignments::DepartmentTree.build(assignments_array)
    end

    # Calculate spotlight stats for by_department (after filters, before sorting)
    if @current_spotlight == "by_department"
      filtered_assignments_array = @assignments.to_a
      @spotlight_stats = calculate_by_department_stats(filtered_assignments_array)
    end

    render layout: determine_layout
  end

  def quick_view
    authorize @assignment, :show?
    unless turbo_frame_request?
      redirect_to organization_assignments_path(@organization, view: "quick_view", assignment: @assignment.id)
      return
    end

    @assignment = Assignment.where(company: @organization).includes(
      :department,
      :assignment_outcomes,
      assignment_abilities: :ability,
      position_assignments: { position: [:title, :position_level] }
    ).find(@assignment.id)
  end

  def show
    authorize @assignment
    
    # Load current holders (teammates with active assignment tenures)
    active_tenures = @assignment.assignment_tenures.active.includes(company_teammate: :person)
    bad_data_issues = []
    @data_quality_warnings = []
    nil_teammate_tenure_ids = []
    raw_holders = active_tenures.filter_map do |tenure|
      teammate = tenure.teammate
      if teammate.nil?
        bad_data_issues << { tenure_id: tenure.id, issue: "nil teammate (tenure has no company_teammate)" }
        nil_teammate_tenure_ids << tenure.id
        nil
      else
        teammate
      end
    end.uniq
    if nil_teammate_tenure_ids.any?
      @data_quality_warnings << "teammate missing for tenure(s): #{nil_teammate_tenure_ids.join(', ')}"
    end

    @data_quality_warnings = []
    valid_holders = raw_holders.filter_map do |teammate|
      person = teammate.person
      if person.nil?
        bad_data_issues << { teammate_id: teammate.id, issue: "nil person for teammate" }
        @data_quality_warnings << "person missing for teammate: #{teammate.id}"
        nil
      else
        teammate
      end
    end

    if bad_data_issues.any?
      Sentry.set_context("assignment_show_bad_data", {
        assignment_id: @assignment.id,
        assignment_slug: @assignment.to_param,
        issues: bad_data_issues
      })
      Sentry.capture_message(
        "Assignment show: bad data (nil teammate or nil person)",
        level: :warning,
        extra: { assignment_id: @assignment.id, issues: bad_data_issues }
      )
    end

    # Sort by last name, preferred name, first name
    @current_holders = valid_holders.sort_by do |teammate|
      person = teammate.person
      [
        person.last_name.to_s.downcase,
        person.preferred_name.to_s.downcase,
        person.first_name.to_s.downcase
      ]
    end
    
    # Build a hash mapping teammate_id to their active tenure's anticipated_energy_percentage
    @holder_energy_percentages = {}
    active_tenures.each do |tenure|
      @holder_energy_percentages[tenure.teammate_id] = tenure.anticipated_energy_percentage
    end
    
    # Analytics data
    # Number of teammates who have ever had a tenure of this assignment
    @teammates_with_tenure_count = @assignment.assignment_tenures
      .select(:teammate_id)
      .distinct
      .count
    
    # Number of total finalized check-ins of this assignment
    @finalized_check_ins_count = AssignmentCheckIn
      .joins(:company_teammate)
      .where(assignment: @assignment)
      .closed
      .count
    
    # Number of active assignment_tenures
    @active_tenures_count = @assignment.assignment_tenures.active.count
    
    # Anticipated_energy_percentage based on all active assignment_tenures
    active_tenures = @assignment.assignment_tenures.active
    if active_tenures.any?
      energy_values = active_tenures.where.not(anticipated_energy_percentage: nil).pluck(:anticipated_energy_percentage)
      @average_energy_percentage = energy_values.any? ? (energy_values.sum.to_f / energy_values.count).round(1) : nil
    else
      @average_energy_percentage = nil
    end
    
    # Number of teammates with finalized check-ins
    @teammates_with_finalized_check_ins_count = AssignmentCheckIn
      .joins(:company_teammate)
      .where(assignment: @assignment)
      .closed
      .select(:teammate_id)
      .distinct
      .count
    
    @official_rating_distribution = []

    # Rating analytics (if >5 teammates with finalized check-ins)
    if @teammates_with_finalized_check_ins_count > 5
      rating_check_ins = AssignmentCheckIn
        .joins(:company_teammate)
        .where(assignment: @assignment)
        .closed
        .where.not(official_rating: nil)

      rating_counts = rating_check_ins.group(:official_rating).count
      @most_popular_official_rating = rating_counts.max_by { |_k, v| v }&.first
      official_rating_colors = {
        'working_to_meet' => '#ffc107', # yellow
        'meeting' => '#0d6efd',         # blue
        'exceeding' => '#198754'        # green
      }
      @official_rating_distribution = rating_counts.map do |rating, count|
        {
          name: rating.to_s.humanize,
          y: count,
          color: official_rating_colors[rating.to_s]
        }
      end
    else
      @most_popular_official_rating = nil
    end

    @survey_analytics = AssignmentSurveys::AssignmentAnalytics.new(
      assignment: @assignment,
      viewer: current_company_teammate,
      organization: @organization
    ).call
    @expectation_alignment_score = AssignmentSurveys::ExpectationAlignmentScore.for_viewer(
      assignment: @assignment,
      viewer: current_company_teammate,
      organization: @organization
    )

    viewer_holds = @assignment.assignment_tenures.active.exists?(teammate_id: current_company_teammate&.id)
    @survey_cta_due_status = if viewer_holds && current_company_teammate
      AssignmentSurveys::DueStatus.for(teammate: current_company_teammate, assignment: @assignment)
    end
    @viewer_holds_assignment = viewer_holds

    scoped_assignment_ids = policy_scope(Assignment).where(company: @assignment.company).unarchived.pluck(:id)
    @accountability_flow = Assignments::AccountabilityFlowGraph.new(
      assignment: @assignment,
      organization: @organization,
      scoped_assignment_ids: scoped_assignment_ids
    )

    # Load positions that require or suggest this assignment
    @position_assignments = @assignment.position_assignments
      .includes(position: [:title, :position_level])
      .joins(position: [:title, :position_level])
      .order('position_assignments.assignment_type, titles.external_title, position_levels.level')

    # Active teams that list this assignment as a need (required / nice-to-have)
    @team_assignment_needs = @assignment.team_assignment_needs
      .joins(:team)
      .merge(Team.active)
      .includes(:team)
      .order(Arel.sql("CASE team_assignment_needs.need_type WHEN 'required' THEN 0 ELSE 1 END"), "teams.name ASC")

    @assignment_clarity_run = @assignment.latest_assignment_clarity_consultation

    assign_public_kudos_for_rateable_card!(
      organization: @organization,
      rateable_type: "Assignment",
      rateable_id: @assignment.id,
      rateable_display_name: @assignment.title
    )

    @assignments_by_department_for_switcher = AssignmentsByDepartmentForSwitcher.call(
      scope: policy_scope(Assignment).where(company: @organization)
    )

    linked_clarity = @assignment.clarity_documents.unarchived.ordered.includes(:owner, :blocks).to_a
    @clarity_documents = linked_clarity.select { |document| policy(document).show? }
    @restricted_clarity_document_count = linked_clarity.size - @clarity_documents.size
    @can_create_clarity_documents = DocumentPolicy.new(
      pundit_user,
      Document.new(organization: @organization)
    ).create?
    @can_link_clarity_documents = policy(@assignment).show?
    @can_react_to_clarity_documents = DocumentPolicy.new(
      pundit_user,
      Document.new(organization: @organization, organization_id: @organization.id)
    ).react?
    @latest_clarity_reactions_by_document_id = DocumentReaction.latest_by_document_for(
      company_teammate: current_company_teammate,
      document_ids: @clarity_documents.map(&:id)
    )

    render layout: determine_layout
  end

  def new
    @assignment = @organization.assignments.build
    @assignment_decorator = AssignmentDecorator.new(@assignment)
    @form = AssignmentForm.new(@assignment)
    @form.current_person = current_person
    @form.instance_variable_set(:@form_data_empty, true)
    authorize @assignment
    render layout: determine_layout
  end

  def create
    @assignment = @organization.assignments.build
    @assignment_decorator = AssignmentDecorator.new(@assignment)
    @form = AssignmentForm.new(@assignment)
    @form.current_person = current_person
    
    authorize @assignment
    
    # Set flag for empty form data validation
    assignment_params_hash = assignment_params || {}
    @form.instance_variable_set(:@form_data_empty, assignment_params_hash.empty?)

    if @form.validate(assignment_params) && @form.save
      # Create external references if URLs provided
      create_external_references(@assignment, params[:assignment])
      
      # Create outcomes from textarea if provided
      if params[:assignment][:outcomes_textarea].present?
        @assignment.create_outcomes_from_textarea(params[:assignment][:outcomes_textarea])
      end
      
      redirect_to organization_assignment_path(@organization, @assignment), notice: 'Assignment was successfully created.'
    else
      # Preserve outcomes_textarea for re-render
      @form.outcomes_textarea = params[:assignment][:outcomes_textarea] if params[:assignment][:outcomes_textarea].present?
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @assignment_decorator = AssignmentDecorator.new(@assignment)
    @form = AssignmentForm.new(@assignment)
    @form.current_person = current_person
    authorize @assignment
    render layout: determine_layout
  end

  def update
    @assignment_decorator = AssignmentDecorator.new(@assignment)
    @form = AssignmentForm.new(@assignment)
    @form.current_person = current_person
    
    authorize @assignment
    
    # Set flag for empty form data validation
    assignment_params_hash = assignment_params || {}
    @form.instance_variable_set(:@form_data_empty, assignment_params_hash.empty?)

    if @form.validate(assignment_params) && @form.save
      update_external_references(@assignment, params[:assignment])
      
      # Handle existing outcomes updates and deletions
      handle_existing_outcomes(params)
      
      # Handle new outcomes from textarea
      if params[:assignment][:outcomes_textarea].present?
        @assignment.create_outcomes_from_textarea(params[:assignment][:outcomes_textarea])
      end
      
      redirect_to organization_assignment_path(@organization, @assignment), notice: 'Assignment was successfully updated.'
    else
      # Preserve outcomes_textarea for re-render
      @form.outcomes_textarea = params[:assignment][:outcomes_textarea] if params[:assignment][:outcomes_textarea].present?
      
      flash[:alert] = @form.errors.full_messages.join(', ') if @form.errors.any?
      
      error_message = @form.errors.full_messages.any? ? @form.errors.full_messages.join(', ') : 'Unknown validation error'
      flash[:alert] = "Failed to update assignment: #{error_message}"
      redirect_to edit_organization_assignment_path(@organization, @assignment)
    end
  end

  def destroy
    authorize @assignment
    @assignment.destroy
    redirect_to organization_assignments_path(@organization), notice: 'Assignment was successfully deleted.'
  end

  def customize_view
    authorize @organization, :show?
    
    # Use query object to get current state (no policy_scope needed for filters only)
    query = AssignmentsQuery.new(
      @organization,
      params,
      current_person: current_person,
      current_teammate: current_company_teammate
    )
    @current_filters = query.current_filters
    @current_show_archived = query.show_archived?
    @current_membership = query.current_membership
    @current_sort = query.current_sort_field
    @current_direction = query.current_direction
    @current_view = query.current_view
    @current_spotlight = query.current_spotlight
    
    # Preserve current params for return URL
    return_params = params.except(:controller, :action, :page).permit!.to_h
    @return_url = organization_assignments_path(@organization, return_params)
    @return_text = "Back to Assignments"
    
    render layout: 'overlay'
  end

  def archive
    authorize @assignment, :archive?
    @position_assignments = @assignment.position_assignments.includes(position: :title)
    @active_tenures = @assignment.assignment_tenures.active.includes(company_teammate: :person)
    @position_assignments_count = @position_assignments.size
    @active_tenures_count = @active_tenures.size
    @archivable = @assignment.archivable?
    render layout: determine_layout
  end

  def execute_archive
    authorize @assignment, :archive?
    unless @assignment.archivable?
      redirect_to archive_organization_assignment_path(@organization, @assignment),
                  alert: 'Cannot archive: remove all position assignments and active assignment tenures first.'
      return
    end
    @assignment.archive!(closed_by_teammate: current_company_teammate)
    redirect_to organization_assignment_path(@organization, @assignment), notice: 'Assignment was successfully archived.'
  end

  def bulk_remove_from_positions
    authorize @assignment, :bulk_remove_from_positions?
    unless params[:confirm_bulk_remove_from_positions] == '1'
      redirect_to archive_organization_assignment_path(@organization, @assignment),
                  alert: 'Confirmation required to remove position assignments.'
      return
    end

    result = Assignments::BulkRemoveFromPositionsService.call(assignment: @assignment)
    if result.ok?
      redirect_to archive_organization_assignment_path(@organization, @assignment),
                  notice: "Removed this assignment from #{result.value[:count]} #{'position'.pluralize(result.value[:count])}."
    else
      redirect_to archive_organization_assignment_path(@organization, @assignment), alert: result.error
    end
  end

  def bulk_close_assignment_tenures
    authorize @assignment, :bulk_close_assignment_tenures?
    unless params[:confirm_bulk_close_assignment_tenures] == '1'
      redirect_to archive_organization_assignment_path(@organization, @assignment),
                  alert: 'Confirmation required to close assignment tenures.'
      return
    end

    unless current_company_teammate
      redirect_to archive_organization_assignment_path(@organization, @assignment),
                  alert: 'Unable to identify your teammate record for this organization.'
      return
    end

    result = Assignments::BulkCloseAssignmentTenuresService.call(
      assignment: @assignment,
      creator_teammate: current_company_teammate,
      request_info: build_request_info
    )
    if result.ok?
      count = result.value[:closed_count]
      redirect_to archive_organization_assignment_path(@organization, @assignment),
                  notice: "Closed #{count} active #{'tenure'.pluralize(count)} for this assignment."
    else
      redirect_to archive_organization_assignment_path(@organization, @assignment), alert: result.error
    end
  end

  def restore
    authorize @assignment, :restore?
    @assignment.restore!
    redirect_to organization_assignment_path(@organization, @assignment), notice: 'Assignment was successfully restored.'
  end

  def refresh_expectation_alignment_score
    authorize @assignment, :refresh_expectation_alignment_score?
    AssignmentExpectationAlignmentScoreRefreshJob.perform_later(@assignment.id)
    redirect_to organization_assignment_path(@organization, @assignment),
                notice: "Expectation Alignment Score refresh queued. Refresh this page in a moment."
  end

  def update_view
    authorize @organization, :show?
    
    # Build redirect URL with all view customization params
    # Handle departments as comma-separated list
    redirect_params = {}
    redirect_params[:show_archived] = params[:show_archived] if params[:show_archived].present?
    if params[:departments].present?
      # Convert array to comma-separated string if needed
      departments_value = if params[:departments].is_a?(Array)
        params[:departments].reject(&:blank?).join(',')
      else
        params[:departments].to_s
      end
      redirect_params[:departments] = departments_value if departments_value.present?
    end
    redirect_params[:membership] = params[:membership] if params[:membership].to_s.in?(%w[current possible])
    redirect_params[:outcomes_filter] = params[:outcomes_filter] if params[:outcomes_filter].present?
    redirect_params[:abilities_filter] = params[:abilities_filter] if params[:abilities_filter].present?
    redirect_params[:connections_filter] = params[:connections_filter] if params[:connections_filter].present?
    redirect_params[:major_version] = params[:major_version] if params[:major_version].present?
    redirect_params[:sort] = params[:sort] if params[:sort].present?
    redirect_params[:direction] = params[:direction] if params[:direction].present?
    redirect_params[:view] = params[:view] if params[:view].present?
    redirect_params[:spotlight] = params[:spotlight] if params[:spotlight].present?
    
    redirect_to organization_assignments_path(@organization, redirect_params)
  end

  private

  def set_organization
    @organization = Organization.find(params[:organization_id])
  end

  def set_assignment
    # Include archived so we can show/archive/restore archived assignments
    @assignment = Assignment.where(company: @organization).find(params[:id])
  end

  def load_quick_view_assignment(assignments_array)
    selected_id = params[:assignment].presence
    return if selected_id.blank?

    assignments_array.find { |assignment| assignment.id.to_s == selected_id.to_s }
  end

  def calculate_by_department_stats(assignments)
    # Group assignments by their department (or "No Department" if nil)
    assignments_by_dept = assignments.group_by(&:department)
    
    # Build stats hash with department display names and counts
    stats = {}
    assignments_by_dept.each do |dept, dept_assignments|
      if dept.nil?
        stats[nil] = {
          department: nil,
          display_name: 'No Department',
          count: dept_assignments.count
        }
      else
        stats[dept.id] = {
          department: dept,
          display_name: dept.display_name,
          count: dept_assignments.count
        }
      end
    end
    
    {
      departments: stats,
      total_assignments: assignments.count,
      total_departments: stats.count
    }
  end

  def assignment_params
    params.require(:assignment).permit(:title, :tagline, :department_id, :version_type, :outcomes_textarea, :published_source_url, :draft_source_url)
  end

  def associable_for_goal_management
    @assignment
  end

  def create_external_references(assignment, params)
    if params[:published_source_url].present?
      assignment.create_published_external_reference!(
        url: params[:published_source_url],
        reference_type: 'published'
      )
    end
    
    if params[:draft_source_url].present?
      assignment.create_draft_external_reference!(
        url: params[:draft_source_url],
        reference_type: 'draft'
      )
    end
  end

  def update_external_references(assignment, params)
    # Update or create published reference
    if params[:published_source_url].present?
      if assignment.published_external_reference
        assignment.published_external_reference.update!(url: params[:published_source_url])
      else
        assignment.create_published_external_reference!(url: params[:published_source_url], reference_type: 'published')
      end
    elsif assignment.published_external_reference
      assignment.published_external_reference.destroy
    end
    
    # Update or create draft reference
    if params[:draft_source_url].present?
      if assignment.draft_external_reference
        assignment.draft_external_reference.update!(url: params[:draft_source_url])
      else
        assignment.create_draft_external_reference!(url: params[:draft_source_url], reference_type: 'draft')
      end
    elsif assignment.draft_external_reference
      assignment.draft_external_reference.destroy
    end
  end

  def handle_existing_outcomes(params)
    changed = false
    @assignment.assignment_outcomes.each do |outcome|
      outcome_id = outcome.id.to_s
      
      # Check if this outcome is marked for deletion
      if params[:assignment]["outcome_delete_#{outcome_id}"] == "1"
        outcome.destroy
        changed = true
      else
        # Update the outcome with new values
        description_param = params[:assignment]["outcome_description_#{outcome_id}"]
        type_param = params[:assignment]["outcome_type_#{outcome_id}"]
        
        if description_param.present? && type_param.present?
          outcome.update!(
            description: description_param.strip,
            outcome_type: type_param
          )
          changed = true
        end
      end
    end

    if changed
      @assignment.reload.record_version_for_outcome_changes!(
        change_context: 'Outcomes updated on assignment form'
      )
    end
  end

  def build_request_info
    {
      ip_address: request.remote_ip,
      user_agent: request.user_agent,
      timestamp: Time.current.iso8601
    }
  end

  def set_clarity_link_object!
    @clarity_link_object = @assignment
  end

  def clarity_link_return_url
    organization_assignment_path(@organization, @assignment)
  end

  def clarity_link_object_label
    @assignment.title
  end

  def clarity_link_existing_path
    link_clarity_documents_organization_assignment_path(@organization, @assignment)
  end

  def clarity_create_document_path
    new_organization_clarity_document_path(@organization, assignment_id: @assignment.id)
  end
end
