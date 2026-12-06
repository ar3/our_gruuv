# frozen_string_literal: true

class Organizations::GoalLinkedWorksController < Organizations::OrganizationNamespaceBaseController
  before_action :authenticate_person!
  before_action :set_goal
  before_action :set_linked_work, only: [:destroy, :refresh]

  after_action :verify_authorized

  def new
    authorize GoalLinkedWork.new(goal: @goal)
    load_work_system_form
  end

  def asana
    authorize GoalLinkedWork.new(goal: @goal), :asana?
    load_attach_page
  end

  def slack
    authorize GoalLinkedWork.new(goal: @goal), :slack?
    load_slack_attach_page
  end

  def jira
    authorize GoalLinkedWork.new(goal: @goal), :jira?
    load_jira_attach_page
  end

  def interest
    authorize GoalLinkedWork.new(goal: @goal), :interest?

    result = LinkedWork::RecordWorkSystemInterest.new(
      person: current_person,
      systems: params[:systems],
      other_text: params[:other_text]
    ).call

    if result.success?
      redirect_to new_organization_goal_goal_linked_work_path(@organization, @goal),
                  notice: "Thanks — we saved what you use for task-based work."
    else
      flash.now[:alert] = result.error
      load_work_system_form
      render :new, status: :unprocessable_content
    end
  end

  def create
    authorize GoalLinkedWork.new(goal: @goal)

    result = attach_linked_work

    if result.success?
      notice = result.already_linked ? "That work is already linked. Status was refreshed." : "Linked Work attached."
      redirect_to organization_goal_path(@organization, @goal, anchor: "linked-work"), notice: notice
    else
      flash.now[:alert] = result.error
      if slack_attach?
        load_slack_attach_page
        render :slack, status: :unprocessable_content
      elsif jira_attach?
        load_jira_attach_page
        render :jira, status: :unprocessable_content
      else
        load_attach_page
        render :asana, status: :unprocessable_content
      end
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

  def load_work_system_form
    @known_systems = LinkedWork::RecordWorkSystemInterest::KNOWN_SYSTEMS
    @selected_systems = Array(params[:systems])
    @other_text = params[:other_text].to_s
    previous = InterestSubmission.by_person(current_person).by_source_page("goal_linked_work").recent.first
    @previous_work_system_answer = previous&.current_solution.to_s.presence
  end

  def load_attach_page
    @asana_connected = AsanaService.new(current_company_teammate).authenticated?
    @query = params[:q].to_s.strip
    @catalog = if @asana_connected
      LinkedWork::AsanaCatalog.new(teammate: current_company_teammate, query: @query).call
    end
  end

  def load_slack_attach_page
    connection = LinkedWork::SlackConnection.new(current_company_teammate)
    @slack_connected = connection.connected?
    @slack_lists_ready = connection.lists_ready?
    @slack_needs_reconnect = connection.needs_reconnect?
    @query = params[:q].to_s.strip
    @catalog = if @slack_lists_ready
      LinkedWork::SlackCatalog.new(teammate: current_company_teammate, query: @query).call
    end
  end

  def load_jira_attach_page
    connection = LinkedWork::JiraConnection.new(current_company_teammate)
    @jira_connected = connection.connected?
    @jira_work_ready = connection.work_ready?
    @jira_needs_reconnect = connection.needs_reconnect?
    @query = params[:q].to_s.strip
    @cloud_id = params[:cloud_id].presence || connection.cloud_id
    @catalog = if @jira_work_ready
      LinkedWork::JiraCatalog.new(teammate: current_company_teammate, query: @query, cloud_id: @cloud_id).call
    end
  end

  def slack_attach?
    params[:source].to_s == "slack" || params[:url].to_s.include?("slack.com")
  end

  def jira_attach?
    url = params[:url].to_s
    params[:source].to_s == "jira" || url.include?("atlassian.net") || url.include?("/browse/")
  end

  def attach_linked_work
    if slack_attach?
      LinkedWork::AttachSlack.new(
        goal: @goal,
        teammate: current_company_teammate,
        url: params[:url],
        object_type: params[:object_type],
        external_id: params[:external_id],
        parent_external_id: params[:parent_external_id]
      ).call
    elsif jira_attach?
      LinkedWork::AttachJira.new(
        goal: @goal,
        teammate: current_company_teammate,
        url: params[:url],
        object_type: params[:object_type],
        external_id: params[:external_id],
        cloud_id: params[:cloud_id]
      ).call
    else
      LinkedWork::AttachAsana.new(
        goal: @goal,
        teammate: current_company_teammate,
        url: params[:url],
        object_type: params[:object_type],
        external_id: params[:external_id]
      ).call
    end
  end
end
