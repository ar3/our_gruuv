class Organizations::GetShitDoneController < Organizations::OrganizationNamespaceBaseController
  before_action :require_authentication
  before_action :set_teammate

  def show
    authorize @teammate, :view_check_ins?

    # Load all pending items using centralized service
    query_service = GetShitDoneQueryService.new(teammate: @teammate)
    @observable_moments = query_service.observable_moments
    @pending_acknowledgement_queue = query_service.pending_acknowledgement_queue
    @pending_acknowledgement_count = @pending_acknowledgement_queue.count
    @observation_drafts = query_service.observation_drafts
    @transcript_observation_drafts = query_service.transcript_observation_drafts
    @silent_observations = query_service.silent_observations
    @feedback_expectation_mismatches = query_service.feedback_expectation_mismatches
    @feedback_requests_awaiting_response = query_service.feedback_requests_awaiting_response
    @milestone_cosign_invites_awaiting_response = query_service.milestone_cosign_invites_awaiting_response
    @milestone_awards_pending_for_awarder = query_service.milestone_awards_pending_for_awarder
    @silent_milestones = query_service.silent_milestones
    @goals_needing_check_in = query_service.goals_needing_check_in
    @check_ins_awaiting_input = query_service.check_ins_awaiting_input
    @total_pending = query_service.total_pending_count
    @something_interesting_count = SomethingInterestingQueryService.new(
      teammate: @teammate,
      since: something_interesting_baseline
    ).total_count
    @open_gsd_section = GetShitDoneHelper.sanitize_open_section(params[:open])

    # Refresh header pills before layout render so this page's badges match the page.
    GetShitDoneQueryService.write_header_pending_count!(@teammate, @total_pending)
    SomethingInterestingQueryService.write_header_pending_count!(@teammate, @something_interesting_count)
  end


  def something_interesting
    authorize @teammate, :view_check_ins?

    @last_visited_at = something_interesting_last_visited_at
    baseline = something_interesting_baseline
    @since = parsed_since_param || baseline

    query_service = SomethingInterestingQueryService.new(teammate: @teammate, since: @since)
    @goals_by_those_i_serve = query_service.goals_updated_by_those_i_serve
    @goals_on_my_teams = query_service.goals_updated_on_my_teams
    @assignments_updated = query_service.assignments_updated
    @abilities_updated = query_service.abilities_updated
    @observations_about_those_i_serve = query_service.observations_about_those_i_serve
    @observations_about_me = query_service.observations_about_me
    @observation_comments = query_service.observation_comments
    @block_comments = query_service.block_comments
    @check_in_warnings_for_those_i_serve = query_service.check_in_warnings_for_those_i_serve
    @check_in_warnings_for_me = query_service.check_in_warnings_for_me
    @public_slack_pogos_about_me = query_service.public_slack_pogos_about_me
    @slack_pogos_i_discovered = query_service.slack_pogos_i_discovered

    # The tab pill is always "since last visit", independent of the since filter on the page.
    @something_interesting_count =
      if @since == baseline
        query_service.total_count
      else
        SomethingInterestingQueryService.new(teammate: @teammate, since: baseline).total_count
      end

    # SI visit: header SI → 0 (seen); refresh GSD so both pills are up to date on this page.
    SomethingInterestingQueryService.bust_header_pending_count_cache!(@teammate)
    GetShitDoneQueryService.refresh_header_pending_count!(@teammate)
  end

  private

  def something_interesting_last_visited_at
    SomethingInterestingQueryService.last_visited_at(@teammate)
  end

  def something_interesting_baseline
    SomethingInterestingQueryService.baseline(@teammate)
  end

  def parsed_since_param
    return nil if params[:since].blank?

    Date.parse(params[:since]).beginning_of_day
  rescue ArgumentError, TypeError
    nil
  end

  def require_authentication
    unless current_person
      redirect_unauthenticated_to_login!(message: 'Please log in to access the dashboard.', flash_key: :alert)
    end
  end

  def set_teammate
    @teammate = current_company_teammate
  end
end
