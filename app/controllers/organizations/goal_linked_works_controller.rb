# frozen_string_literal: true

class Organizations::GoalLinkedWorksController < Organizations::OrganizationNamespaceBaseController
  before_action :authenticate_person!
  before_action :set_goal
  before_action :set_linked_work, only: [:destroy, :refresh]

  after_action :verify_authorized

  def new
    authorize GoalLinkedWork.new(goal: @goal)
    load_attach_page
  end

  def create
    authorize GoalLinkedWork.new(goal: @goal)

    result = LinkedWork::AttachAsana.new(
      goal: @goal,
      teammate: current_company_teammate,
      url: params[:url],
      object_type: params[:object_type],
      external_id: params[:external_id]
    ).call

    if result.success?
      notice = result.already_linked ? "That Asana work is already linked. Status was refreshed." : "Linked Work attached."
      redirect_to organization_goal_path(@organization, @goal, anchor: "linked-work"), notice: notice
    else
      flash.now[:alert] = result.error
      load_attach_page
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    authorize @linked_work
    @linked_work.destroy!
    redirect_to organization_goal_path(@organization, @goal, anchor: "linked-work"), notice: "Linked Work removed."
  end

  def refresh
    authorize @linked_work
    result = LinkedWork::Refresh.new(linked_work: @linked_work, teammate: current_company_teammate).call
    if result.success?
      redirect_to organization_goal_path(@organization, @goal, anchor: "linked-work"), notice: "Linked Work refreshed."
    else
      redirect_to organization_goal_path(@organization, @goal, anchor: "linked-work"), alert: result.error
    end
  end

  def refresh_all
    authorize GoalLinkedWork.new(goal: @goal), :refresh_all?

    errors = []
    @goal.goal_linked_works.find_each do |linked_work|
      result = LinkedWork::Refresh.new(linked_work: linked_work, teammate: current_company_teammate).call
      errors << result.error unless result.success?
    end

    if errors.any?
      redirect_to organization_goal_path(@organization, @goal, anchor: "linked-work"), alert: errors.uniq.to_sentence
    else
      redirect_to organization_goal_path(@organization, @goal, anchor: "linked-work"), notice: "Linked Work refreshed."
    end
  end

  private

  def set_goal
    @goal = Goal.find(params[:goal_id])
    @organization = Organization.find(params[:organization_id])
    authorize @goal, :show?
  end

  def set_linked_work
    @linked_work = @goal.goal_linked_works.find(params[:id])
  end

  def load_attach_page
    @asana_connected = AsanaService.new(current_company_teammate).authenticated?
    @query = params[:q].to_s.strip
    @catalog = if @asana_connected
      LinkedWork::AsanaCatalog.new(teammate: current_company_teammate, query: @query).call
    end
  end
end
