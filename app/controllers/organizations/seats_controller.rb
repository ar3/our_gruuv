class Organizations::SeatsController < Organizations::OrganizationNamespaceBaseController
  include ClarityLibraryObjectLinking

  before_action :set_seat, only: [:show, :edit, :update, :reconcile, :manage_titles, :update_titles, :archive, :execute_archive, :restore, :choose_clarity_document, :link_clarity_documents, :quick_view]
  before_action :set_related_data, only: [:new, :edit, :create, :update]

  def index
    authorize company, :view_seats?
    
    # Handle preset application (if preset is selected and no discrete options changed)
    apply_preset_if_selected
    
    # Use SeatsQuery for filtering and sorting
    query = SeatsQuery.new(organization, params)
    
    # Get filtered seats
    filtered_seats = policy_scope(query.call)
    
    # Handle hierarchy view
    if query.current_view == 'seat_hierarchy'
      # Build hierarchy tree
      hierarchy_query = SeatHierarchyQuery.new(organization: organization)
      full_hierarchy_tree = hierarchy_query.call
      
      # Apply filters to hierarchy tree
      filtered_seat_ids = filtered_seats.map(&:id).to_set
      @hierarchy_tree = filter_hierarchy_tree(full_hierarchy_tree, filtered_seat_ids)
      
      # Find unassigned seats (seats with no parent) matching filters
      @unassigned_seats = filtered_seats.select { |seat| seat.reports_to_seat_id.nil? }
      
      @filtered_seats = filtered_seats.to_a
    else
      # For other views, use filtered seats directly
      @filtered_seats = filtered_seats.to_a
      
      # For seat_maap_health view, group by title
      if query.current_view == 'seat_maap_health'
        @seats_by_title = @filtered_seats.group_by(&:title)
        @titles = @seats_by_title.keys.sort_by(&:external_title)
        
        # Preload maturity data for all titles
        @titles.each do |title|
          title.maap_maturity_phase
        end
      end
      
      # For table, table_with_employee, and quick_view, group by department
      if ['table', 'table_with_employee', 'quick_view'].include?(query.current_view)
        # Eager load title and department to avoid N+1 queries
        @filtered_seats = filtered_seats.includes(title: :department).to_a
        
        # Group seats by department (using title's department)
        @seats_by_department = @filtered_seats.group_by { |seat| seat.title&.department }
        
        # Sort departments hierarchically by display_name (which includes full path)
        # This will naturally sort: Company, Company > Department A, Company > Department A > Department A.1, etc.
        @seats_by_department = @seats_by_department.sort_by do |department, _seats|
          # nil departments (no department) should come first, then sort by display_name
          department ? [1, department.display_name] : [0, '']
        end.to_h
        
        # Sort seats within each department: first by title external_title, then by seat_needed_by
        @seats_by_department.each do |_department, seats|
          seats.sort_by! { |seat| [seat.title&.external_title || '', seat.seat_needed_by || Date.today] }
        end
        
        # Pre-calculate counts for each department to avoid N+1 queries
        @department_stats = {}
        @seats_by_department.each do |department, seats|
          distinct_titles_count = seats.map { |s| s.title&.id }.compact.uniq.count
          total_seats_count = seats.size
          @department_stats[department] = {
            titles_count: distinct_titles_count,
            seats_count: total_seats_count
          }
        end
      end
    end
    
    # Store current filter/sort state for view
    @current_filters = query.current_filters
    @current_sort = query.current_sort_field
    @current_direction = query.current_direction
    @current_view = query.current_view
    @current_spotlight = query.current_spotlight
    @current_has_direct_reports = query.current_has_direct_reports
    @has_active_filters = query.has_active_filters?

    @spotlight_stats = calculate_spotlight_stats

    if @current_view == "quick_view"
      @seats_quick_view_tree = Seats::QuickViewTree.build(@filtered_seats)
      @quick_view_seat = load_quick_view_seat
      @quick_view_title = @quick_view_seat.present? ? nil : load_quick_view_title
      @quick_view_title_seats = if @quick_view_title.present?
        @filtered_seats.select { |seat| seat.title_id == @quick_view_title.id }
      else
        []
      end
    end
    
    # Create debug data if debug parameter is present
    if params[:debug] == 'true'
      debug_service = Debug::SeatsDebugService.new(
        pundit_user: pundit_user,
        organization: organization
      )
      @debug_data = debug_service.call
    end
    
    render layout: determine_layout
  end

  def quick_view
    authorize @seat, :show?
    @seat = Seat.for_organization(organization)
      .includes(:title, :titles, :team, title: :department, employment_tenures: { company_teammate: :person })
      .find(params[:id])
    unless turbo_frame_request?
      redirect_to organization_seats_path(organization, view: "quick_view", seat: @seat.id)
      return
    end
  end

  def show
    authorize @seat
    @show_page_data = Seats::ShowPageData.new(seat: @seat, organization: organization)
    @seats_by_department_for_switcher = SeatsByDepartmentForSwitcher.call(
      scope: policy_scope(Seat.for_organization(organization))
    )
    load_object_linked_clarity_preview!(@seat)
    render layout: determine_layout
  end

  def new
    @seat = Seat.new
    authorize @seat
    render layout: determine_layout
  end

  def create
    @seat = Seat.new(seat_params)
    authorize @seat

    if @seat.save
      redirect_to organization_seat_path(organization, @seat), notice: 'Seat was successfully created.'
    else
      set_related_data
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    authorize @seat
    if @seat.archived?
      redirect_to organization_seat_path(organization, @seat),
                  alert: "Restore this seat to Draft before editing."
      return
    end
    render layout: determine_layout
  end

  def update
    authorize @seat
    if @seat.archived?
      redirect_to organization_seat_path(organization, @seat),
                  alert: "Restore this seat to Draft before editing."
      return
    end

    if @seat.update(seat_params)
      redirect_to organization_seat_path(organization, @seat), notice: 'Seat was successfully updated.'
    else
      set_related_data
      render :edit, status: :unprocessable_entity
    end
  end

  def archive
    authorize @seat, :archive?
    @active_employment_tenures = @seat.blocking_active_employment_tenures
                                      .includes(company_teammate: :person)
                                      .order(started_at: :desc)
    @inactive_employment_tenures = @seat.inactive_employment_tenures
                                        .includes(company_teammate: :person)
                                        .order(ended_at: :desc)
    @archivable = @seat.archivable?
  end

  def execute_archive
    authorize @seat, :archive?
    unless @seat.archivable?
      redirect_to archive_organization_seat_path(organization, @seat),
                  alert: "Cannot archive: end or reassign all active employment tenures on this seat first."
      return
    end

    @seat.archive!
    redirect_to organization_seat_path(organization, @seat), notice: "Seat was successfully archived."
  end

  def restore
    authorize @seat, :restore?
    unless @seat.archived?
      redirect_to organization_seat_path(organization, @seat), alert: "Seat is not archived."
      return
    end

    @seat.restore!
    redirect_to organization_seat_path(organization, @seat), notice: "Seat was restored to Draft."
  end

  def reconcile
    authorize @seat
    @seat.reconcile_state!
    redirect_to organization_seat_path(@organization, @seat), notice: 'Seat state was successfully reconciled.'
  end

  def manage_titles
    authorize @seat, :update?
    if @seat.archived?
      redirect_to organization_seat_path(organization, @seat),
                  alert: "Restore this seat to Draft before editing."
      return
    end
    load_titles_for_manage_page
    render layout: "overlay"
  end

  def update_titles
    authorize @seat, :update?
    if @seat.archived?
      redirect_to organization_seat_path(organization, @seat),
                  alert: "Restore this seat to Draft before editing."
      return
    end

    selected_ids = Array(params[:title_ids]).map(&:to_i).reject(&:zero?).uniq
    if selected_ids.empty?
      redirect_to manage_titles_organization_seat_path(organization, @seat),
                  alert: "Select at least one title for this seat."
      return
    end

    # Keep current primary when still selected; otherwise first selected becomes primary.
    ordered_ids = if selected_ids.include?(@seat.title_id)
      [@seat.title_id] + (selected_ids - [@seat.title_id])
    else
      selected_ids
    end

    if @seat.update(title_ids: ordered_ids)
      redirect_to organization_seat_path(organization, @seat),
                  notice: "Seat titles were successfully updated."
    else
      load_titles_for_manage_page
      flash.now[:alert] = @seat.errors.full_messages.to_sentence
      render :manage_titles, layout: "overlay", status: :unprocessable_entity
    end
  end

  def create_missing_employee_seats
    authorize Seat.new, :create?
    
    result = Seats::CreateMissingEmployeeSeatsService.new(organization).call
    
    if result[:success]
      redirect_to organization_seats_path(organization), notice: "Successfully created #{result[:created_count]} seat(s) for employees."
    else
      redirect_to organization_seats_path(organization), alert: "Failed to create seats: #{result[:errors].join(', ')}"
    end
  end

  def create_missing_title_seats
    authorize Seat.new, :create?
    
    result = Seats::CreateMissingTitleSeatsService.new(organization).call
    
    if result[:success]
      redirect_to organization_seats_path(organization), notice: "Successfully created #{result[:created_count]} seat(s) for position types."
    else
      redirect_to organization_seats_path(organization), alert: "Failed to create seats: #{result[:errors].join(', ')}"
    end
  end

  def customize_view
    # Authorization: require ability to view seats
    authorize company, :view_seats?
    
    # Load current state from params or defaults
    query = SeatsQuery.new(organization, params)
    
    @current_filters = query.current_filters
    @current_sort = query.current_sort_field
    @current_direction = query.current_direction
    @current_view = query.current_view
    @current_spotlight = query.current_spotlight
    @current_has_direct_reports = query.current_has_direct_reports
    @has_active_filters = query.has_active_filters?

    # Preserve current params for return URL (excluding controller/action/page)
    return_params = params.except(:controller, :action, :page).permit!.to_h
    @return_url = organization_seats_path(organization, return_params)
    @return_text = "Back to Seats"

    render layout: 'overlay'
  end

  def update_view
    # Authorization: require ability to view seats
    authorize company, :view_seats?
    
    # Handle preset application if selected
    apply_preset_if_selected
    
    # Build redirect URL with view customization params
    if params[:preset].present?
      # When preset is selected, only include preset-defined params
      preset_params = preset_to_params(params[:preset])
      redirect_params = {}
      
      if preset_params
        # Use preset params directly - Rails path helpers handle arrays automatically
        redirect_params = preset_params.dup
      end
    else
      # When no preset, include all params except Rails internal ones
      redirect_params = params.except(:controller, :action, :authenticity_token, :_method, :commit).permit!.to_h.compact
    end
    
    redirect_to organization_seats_path(organization, redirect_params), notice: 'View updated successfully.'
  end

  private

  def set_seat
    @seat = Seat.includes(:title, :titles, :reports_to_seat, :reporting_seats, employment_tenures: { company_teammate: :person }).find(params[:id])
  rescue ActiveRecord::RecordNotFound
    flash[:error] = "Seat not found"
    redirect_to organization_seats_path(organization)
  end

  def load_quick_view_seat
    selected_id = params[:seat].presence
    return if selected_id.blank?

    Seat.for_organization(organization)
      .includes(:title, :titles, :team, title: :department, employment_tenures: { company_teammate: :person })
      .find_by(id: selected_id)
  end

  def load_quick_view_title
    selected_id = params[:qv_title].presence
    return if selected_id.blank?

    organization.titles
      .includes(:department, :position_major_level)
      .find_by(id: selected_id)
  end

  def set_clarity_link_object!
    @clarity_link_object = @seat
  end

  def clarity_link_return_url
    organization_seat_path(organization, @seat)
  end

  def clarity_link_object_label
    @seat.display_name
  end

  def clarity_link_existing_path
    link_clarity_documents_organization_seat_path(organization, @seat)
  end

  def clarity_create_document_path
    new_organization_clarity_document_path(organization, seat_id: @seat.id)
  end

  def set_related_data
    titles_scope = organization.titles.unarchived
    if @seat&.title_id.present?
      titles_scope = titles_scope.or(organization.titles.where(id: @seat.title_id))
    end
    @titles = titles_scope.includes(:department).ordered

    current_seat_id = @seat&.id || params[:id]
    reportable_scope = Seat.for_organization(organization)
                           .includes(:title, employment_tenures: { company_teammate: :person })
                           .order("titles.external_title ASC, seats.seat_needed_by ASC")
    reportable_scope = reportable_scope.where.not(id: current_seat_id) if current_seat_id.present?
    @reportable_seats = reportable_scope.to_a
  end

  def seat_params
    params.require(:seat).permit(
      :title_id,
      :seat_needed_by,
      :job_classification,
      :team,
      :team_id,
      :reports_to_seat_id,
      :reports,
      :seat_disclaimer,
      :work_environment,
      :physical_requirements,
      :travel,
      :why_needed,
      :why_now,
      :costs_risks,
      :job_posting_url,
      :state
    )
  end

  def load_titles_for_manage_page
    selected_ids = @seat.associated_title_ids
    titles_scope = organization.titles.unarchived
    titles_scope = titles_scope.or(organization.titles.where(id: selected_ids)) if selected_ids.any?
    @titles = titles_scope.includes(:department, :position_major_level).sort_by do |title|
      dept_key = title.department ? [1, title.department.display_name.to_s.downcase] : [0, ""]
      dept_key + [title.external_title.to_s.downcase]
    end
    @selected_title_ids = selected_ids.to_set
  end

  def calculate_spotlight_stats
    # Calculate employee seat statistics
    active_teammates = CompanyTeammate.for_organization_hierarchy(organization)
                                .where.not(first_employed_at: nil)
                                .where(last_terminated_at: nil)
    
    active_employment_tenures = EmploymentTenure.active
                                                 .where(company: organization)
                                                 .includes(:seat, :position)
    
    employees_with_seats = active_employment_tenures.select { |et| et.seat.present? }.count
    employees_without_seats = active_employment_tenures.select { |et| et.seat.nil? }.count
    total_active_employees = active_employment_tenures.count
    
    # Calculate title seat statistics
    titles = organization.titles.includes(:seats)
    titles_with_seats = titles.select { |title| Seat.left_joins(:seat_titles).where('seats.title_id = :title_id OR seat_titles.title_id = :title_id', title_id: title.id).exists? }.count
    titles_without_seats = titles.count - titles_with_seats
    total_titles = titles.count
    
    {
      employees: {
        total: total_active_employees,
        with_seats: employees_with_seats,
        without_seats: employees_without_seats
      },
      titles: {
        total: total_titles,
        with_seats: titles_with_seats,
        without_seats: titles_without_seats
      }
    }
  end

  def apply_preset_if_selected
    return unless params[:preset].present?
    
    preset_params = preset_to_params(params[:preset])
    
    if preset_params
      preset_params.each do |key, value|
        params[key] = value
      end
    end
  end

  def preset_to_params(preset_name)
    case preset_name.to_s
    when 'seat_hierarchy'
      {
        view: 'seat_hierarchy'
      }
    else
      nil
    end
  end

  def filter_hierarchy_tree(hierarchy_tree, filtered_seat_ids)
    # Recursively filter the hierarchy tree to only include nodes matching filters
    hierarchy_tree.map do |node|
      seat_id = node[:seat]&.id
      next nil unless seat_id && filtered_seat_ids.include?(seat_id)
      
      # Recursively filter children
      filtered_children = filter_hierarchy_tree(node[:children] || [], filtered_seat_ids).compact
      
      # Recalculate counts based on filtered children
      direct_reports_count = filtered_children.length
      total_reports_count = direct_reports_count + filtered_children.sum { |child| child[:total_reports_count] || 0 }
      
      {
        seat: node[:seat],
        children: filtered_children,
        direct_reports_count: direct_reports_count,
        total_reports_count: total_reports_count
      }
    end.compact
  end
end
