class Organizations::AspirationsController < Organizations::OrganizationNamespaceBaseController
  include AssignsPublicKudosRateableCard
  include Organizations::AssociableGoalManagement
  include ClarityLibraryObjectLinking

  before_action :authenticate_person!
  before_action :set_aspiration, only: [:show, :edit, :update, :destroy, :refresh_expectation_alignment_score, :choose_manage_goals, :manage_goals, :associate_existing_goals, :choose_clarity_document, :link_clarity_documents]

  def index
    authorize company, :view_aspirations?
    # Show aspirations for the company
    @aspirations = policy_scope(Aspiration).for_company(company).includes(department: :parent_department).ordered
    render layout: determine_layout
  end

  def show
    authorize @aspiration

    @expectation_alignment_score = Aspirations::ExpectationAlignmentScore.for_viewer(
      aspiration: @aspiration,
      viewer: current_company_teammate,
      organization: @organization
    )

    assign_public_kudos_for_rateable_card!(
      organization: @organization,
      rateable_type: "Aspiration",
      rateable_id: @aspiration.id,
      rateable_display_name: @aspiration.name
    )

    load_object_linked_clarity_preview!(@aspiration)

    render layout: determine_layout
  end

  def refresh_expectation_alignment_score
    authorize @aspiration, :refresh_expectation_alignment_score?
    AspirationExpectationAlignmentScoreRefreshJob.perform_later(@aspiration.id)
    redirect_to organization_aspiration_path(@organization, @aspiration),
                notice: "Values Expectation Alignment Score refresh queued. Refresh this page in a moment."
  end

  def new
    @aspiration = Aspiration.new(company: company)
    @aspiration_decorator = AspirationDecorator.new(@aspiration)
    @form = AspirationForm.new(@aspiration)
    @form.current_person = current_person
    @form.instance_variable_set(:@form_data_empty, true)
    @departments = Department.for_company(company).active.ordered
    authorize @aspiration
    render layout: determine_layout
  end

  def create
    @aspiration = Aspiration.new(company: company)
    @aspiration_decorator = AspirationDecorator.new(@aspiration)
    @form = AspirationForm.new(@aspiration)
    @form.current_person = current_person
    @departments = Department.for_company(company).active.ordered
    
    # Set flag for empty form data validation
    aspiration_params_hash = aspiration_params || {}
    @form.instance_variable_set(:@form_data_empty, aspiration_params_hash.empty?)
    
    authorize @aspiration

    if @form.validate(aspiration_params) && @form.save
      redirect_to organization_aspirations_path(@organization), notice: 'Aspiration was successfully created.'
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @aspiration_decorator = AspirationDecorator.new(@aspiration)
    @form = AspirationForm.new(@aspiration)
    @form.current_person = current_person
    @departments = Department.for_company(company).active.ordered
    authorize @aspiration
    render layout: determine_layout
  end

  def update
    @aspiration_decorator = AspirationDecorator.new(@aspiration)
    @form = AspirationForm.new(@aspiration)
    @form.current_person = current_person
    @departments = Department.for_company(company).active.ordered
    authorize @aspiration

    # Set flag for empty form data validation
    aspiration_params_hash = aspiration_params || {}
    @form.instance_variable_set(:@form_data_empty, aspiration_params_hash.empty?)

    if @form.validate(aspiration_params) && @form.save
      redirect_to organization_aspirations_path(@organization), notice: 'Aspiration was successfully updated.'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    authorize @aspiration
    @aspiration.soft_delete!
    redirect_to organization_aspirations_path(@organization), notice: 'Aspiration was successfully deleted.'
  end

  private

  def set_organization
    @organization = Organization.find(params[:organization_id])
  end

  def set_aspiration
    @aspiration = company.aspirations.includes(:department).find(params[:id])
  end

  def set_clarity_link_object!
    @clarity_link_object = @aspiration
  end

  def clarity_link_return_url
    organization_aspiration_path(@organization, @aspiration)
  end

  def clarity_link_object_label
    @aspiration.name
  end

  def clarity_link_existing_path
    link_clarity_documents_organization_aspiration_path(@organization, @aspiration)
  end

  def clarity_create_document_path
    new_organization_clarity_document_path(@organization, aspiration_id: @aspiration.id)
  end

  def associable_for_goal_management
    @aspiration
  end

  def aspiration_params
    params.require(:aspiration).permit(:name, :description, :sort_order, :department_id, :version_type)
  end
end
