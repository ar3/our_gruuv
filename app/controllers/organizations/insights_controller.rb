class Organizations::InsightsController < Organizations::OrganizationNamespaceBaseController
  include InsightsTimeframeSelection

  helper OgScorecardHelper

  def index
    authorize company, :show?
    @insight_links = build_insight_links
  end

  def og_scorecard
    authorize company, :view_observations?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)
    week_starts_asc = og_scorecard_week_starts(chart_range)
    @week_labels = week_starts_asc.reverse.map { |d| d.strftime('%b %d, %Y') }
    @thresholds_by_key = Insights::OgScorecard::ThresholdsForCompany.call(company)
    @can_configure_thresholds = policy(organization).customize_company?
    @metric_registry_groups = Insights::OgScorecard::MetricRegistry.grouped
    @og_scorecard_selected_department_ids = Array(params[:department_id]).map(&:to_s).reject(&:blank?)
    @og_scorecard_selected_manager_ids = Array(params[:manager_id]).map(&:to_s).reject(&:blank?)
    @og_scorecard_departments = Insights::OgScorecard::TeammateFilter.available_departments(company)
    @og_scorecard_manager_options = Insights::OgScorecard::TeammateFilter.available_manager_options(
      company: company,
      current_company_teammate: current_company_teammate
    )
    filtered_teammate_ids = Insights::OgScorecard::TeammateFilter.call(
      company: company,
      current_company_teammate: current_company_teammate,
      department_ids: @og_scorecard_selected_department_ids,
      manager_ids: @og_scorecard_selected_manager_ids
    )
    @scorecard = Insights::OgScorecardBuilder.new(
      company: company,
      week_starts: week_starts_asc,
      chart_range: chart_range,
      thresholds_by_key: @thresholds_by_key,
      teammate_ids: filtered_teammate_ids
    ).call
    @gruuv_health_backfill_enqueued = @scorecard[:gruuv_health_backfill_enqueued]
  end

  def update_og_scorecard_thresholds
    authorize organization, :customize_company?

    Insights::OgScorecard::ThresholdsUpsert.call(
      company: company,
      params: params.fetch(:thresholds, {}).permit!.to_h
    )
    redirect_to organization_insights_og_scorecard_path(
      organization,
      **og_scorecard_timeframe_redirect_params
    ), notice: 'Scorecard thresholds saved.'
  end

  def real_og_leaders
    authorize company, :view_observations?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @insights_chart_period_label = insights_chart_title_period(@timeframe, range, chart_range)
    @board = %w[ogos goals org_goals check_ins feedback_requests].include?(params[:board].to_s) ? params[:board].to_s : 'ogos'

    case @board
    when 'goals'
      @real_og_leaders_goals = Insights::RealOgLeadersGoalsBuilder.new(company: company, range: range).call
    when 'org_goals'
      @real_og_leaders_org_goals = Insights::RealOgLeadersOrgGoalsBuilder.new(company: company, range: range).call
    when 'check_ins'
      @department_health_rows = build_department_health_rows(company)
      @department_health_rows.sort_by! { |row| -row[:completion_rate].to_f }
    when 'feedback_requests'
      @real_og_leaders_feedback_requests = Insights::RealOgLeadersFeedbackRequestsBuilder.new(
        company: company,
        range: range
      ).call
    else
      @real_og_leaders = Insights::RealOgLeadersBuilder.new(company: company, range: range).call
    end
  end

  def seats
    authorize company, :view_seats?

    @organization = company
    load_seat_insights_data!
  end

  def seats_titles_positions
    authorize company, :view_seats?

    @organization = company

    # Title statistics
    titles = Title.where(company: company)
    @total_titles = titles.count
    @titles_by_department = titles
      .joins(:department)
      .where.not(department_id: nil)
      .group('departments.name')
      .count
    @titles_no_department = titles.where(department_id: nil).count

    # Position statistics
    positions = Position.joins(:title).where(titles: { company_id: company.id })
    @total_positions = positions.count

    # Titles by position count
    @titles_by_position_count = titles
      .left_joins(:positions)
      .group('titles.id')
      .count('positions.id')
      .values
      .tally
      .sort_by { |k, _v| k }
      .to_h

    # Positions by required assignment count
    @positions_by_required_assignment_count = positions
      .left_joins(:position_assignments)
      .where(position_assignments: { assignment_type: 'required' })
      .or(positions.left_joins(:position_assignments).where(position_assignments: { id: nil }))
      .group('positions.id')
      .count('position_assignments.id')
      .values
      .tally
      .sort_by { |k, _v| k }
      .to_h

    @title_paths_overview = Insights::TitlePathsOverview.call(
      organization: company,
      department_id: params[:department_id]
    )
  end
  
  def assignments
    authorize company, :view_assignments?

    @organization = company
    @total_assignments = Assignment.unarchived.where(company: company).count
    assignments_scope = Assignment.unarchived.for_company(company)
    @outcomes_distribution_chart_data = assignments_outcomes_distribution_chart_data(assignments_scope)
    @positions_distribution_chart_data = assignments_positions_distribution_chart_data(assignments_scope)

    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)
    @assignments_updated_chart_data = assignments_updated_chart_data(company, chart_range)
    @finalized_check_ins_chart_data = assignments_finalized_check_ins_chart_data(company, chart_range)
    @observation_ratings_chart_data = assignments_observation_ratings_chart_data(company, chart_range)
    @survey_insights = AssignmentSurveys::InsightsAnalytics.new(
      organization: company,
      chart_range: chart_range
    ).call
  end

  def clarity_library
    authorize company, :clarity_library_health?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (26.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)
    analytics = ClarityLibrary::InsightsAnalytics.new(
      organization: company,
      chart_range: chart_range,
      documents: policy_scope(Document)
    ).call
    @kind_distribution = analytics[:kind_distribution]
    @status_over_time = analytics[:status_over_time]
    @album_distribution = analytics[:album_distribution]
    @status_over_time_chart_data = clarity_library_status_over_time_chart_data(@status_over_time)
    @kind_distribution_chart_data = clarity_library_kind_distribution_chart_data(@kind_distribution)
  end
  
  def abilities
    authorize company, :view_abilities?

    @organization = company
    @total_abilities = Ability.unarchived.where(company: company).count
    abilities_scope = Ability.unarchived.for_company(company)
    @milestones_distribution_chart_data = abilities_milestones_distribution_chart_data(abilities_scope)
    @assignments_per_ability_chart_data = abilities_assignments_per_milestone_chart_data(abilities_scope)

    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)
    @abilities_updated_chart_data = abilities_updated_chart_data(company, chart_range)
    @observation_ratings_chart_data = abilities_observation_ratings_chart_data(company, chart_range)
  end

  def milestones
    authorize company, :view_abilities?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)
    @milestones_earned_chart_data = abilities_milestones_earned_chart_data(company, chart_range)
    @milestones_overview = Insights::MilestonesOverview.new(organization: company, range: range).call
  end

  def values
    authorize company, :view_aspirations?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)

    @values_query = Insights::ValuesLivingAndChampionsQuery.new(
      company: company,
      published_at_range: range
    )
    @living_ranked = @values_query.living_ranked
  end

  def goals
    authorize company, :view_goals?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)
    goals_scope = goals_base_scope
    @goals_chart_data = GoalsChartSeries.stacked_series(chart_range, goals_scope)
    @goals_lifecycle_chart_data = GoalsChartSeries.lifecycle_series(chart_range, goals_scope)
    @goals_employees_chart_data = GoalsChartSeries.employees_goal_weekly_status_series(chart_range, goals_scope)
    @goals_association_chart_data = GoalsChartSeries.association_structure_series(chart_range, goals_scope)
    @goals_summary = Insights::GoalsSummaryStats.new(goals_scope: goals_scope, range: chart_range).call
    @goals_summary_timespan_label = format(
      "During the timespan between %s and %s…",
      chart_range.begin.in_time_zone.strftime("%b %-d, %Y"),
      chart_range.end.in_time_zone.strftime("%b %-d, %Y")
    )

    # Goals network graph: active + completed in last 90 days, company-level visibility
    @goals_for_network_graph, @goal_links_for_network_graph = goals_network_graph_data
  end

  def teams
    authorize company, :view_goals?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)
    @teams_overview = Insights::TeamsOverview.new(organization: company, chart_range: chart_range).call
  end

  def departments
    authorize company, :view_titles?

    @organization = company
    @departments_overview = Insights::DepartmentsOverview.call(organization: company)
  end

  def prompts
    authorize company, :view_prompts?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)
    @prompts_answers_chart_data = prompts_answers_chart_series(chart_range)
    @prompts_teammates_chart_data = prompts_teammates_chart_series(chart_range)
    @prompts_download_teammate_count = prompts_download_teammate_scope.count
  end

  def prompts_download
    authorize company, :view_prompts?

    teammate_ids = prompts_download_teammate_scope.pluck(:id)
    csv_content = PromptsInsightsCsvBuilder.new(company, teammate_ids: teammate_ids).call
    filename = "active_prompts_#{Time.current.strftime('%Y%m%d_%H%M%S')}.csv"
    send_data csv_content,
              filename: filename,
              type: 'text/csv',
              disposition: 'attachment'
  end

  def feedback_requests
    authorize company, :view_feedback_requests?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)
    @feedback_requests_created_chart_data = feedback_requests_created_chart_series(chart_range)
    @feedback_observations_published_chart_data = feedback_observations_published_chart_series(chart_range)
    @top_feedback_givers = top_feedback_givers_for_insights(range)
    @top_assignments_feedback_requested = top_assignments_feedback_requested_for_insights(range)
    @top_abilities_feedback_requested = top_abilities_feedback_requested_for_insights(range)
  end

  def og_consultations
    authorize company, :show?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)

    scoped = og_consultations_scope(range)
    chart_scoped = og_consultations_scope(chart_range)

    @og_consultations_by_kind_week_chart_data = og_consultations_by_kind_week_chart_series(chart_scoped, chart_range)
    @og_consultations_kinds_pie_chart_data = og_consultations_kinds_pie_chart_data(scoped)
    @og_consultations_status_counts = og_consultations_status_counts(scoped)
    @top_og_consultation_runners = top_og_consultation_runners_for_insights(scoped)
    @og_consultations_total_count = scoped.count
    @health_nudge_insights = HealthNudges::InsightsAnalytics.call(
      organization: company,
      range: range,
      chart_range: chart_range
    )
  end

  def observations_values_counts_download
    authorize company, :view_observations?

    @timeframe = parse_timeframe(params[:timeframe])
    range, = insights_date_range_and_custom_fields

    csv_content = Insights::ObservationsValuesCountsCsvBuilder.new(
      company,
      published_at_range: range,
      show_private_counts: policy(company).manage_employment?
    ).call
    filename = "observation_values_counts_#{Time.current.strftime('%Y%m%d_%H%M%S')}.csv"
    send_data csv_content,
              filename: filename,
              type: 'text/csv',
              disposition: 'attachment'
  end

  def observations
    authorize company, :view_observations?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    @weekly_ogo_announcement = Insights::WeeklyOgoAnnouncement.call(company: company)

    base_scope = Observation.for_company(company).not_soft_deleted.published
    base_scope = base_scope.where(observed_at: range) if range

    chart_range = range || (52.weeks.ago..Time.current)
    @insights_chart_period_label = insights_chart_title_period(@timeframe, range, chart_range)
    @observations_chart_data = observations_chart_series_by_privacy(base_scope, chart_range)
    @observations_by_observer_affiliation_chart_data = Insights::ObservationsInternalExternalChart.call(
      base_scope: base_scope,
      chart_range: chart_range,
      organization: company
    )
    @observations_by_observer_department_chart_data = observations_by_observer_department_chart_series(base_scope, chart_range)
    @observations_by_department_chart_data = observations_by_department_chart_series(base_scope, chart_range)
    @observations_privacy_pie_chart_data = observations_privacy_pie_chart_data_from_scope(base_scope)
    @observations_observer_affiliation_pie_chart_data =
      stacked_series_to_pie_points(@observations_by_observer_affiliation_chart_data)
    @observations_observer_department_pie_chart_data = stacked_series_to_pie_points(@observations_by_observer_department_chart_data)
    @observations_observee_department_pie_chart_data = stacked_series_to_pie_points(@observations_by_department_chart_data)
    @observations_insights_summary = observations_insights_summary_stats(base_scope)
    @observations_feelings_pie_chart_data = observations_feelings_pie_chart_data(range)
    @observations_ratings_pie_chart_data = observations_ratings_pie_chart_data(range)
    @observations_rating_health_ratios = observations_rating_health_ratios(range)
    @observations_publish_category_chart_data = observations_publish_category_chart_series(chart_range)
    @observations_publish_category_pie_chart_data =
      stacked_series_to_pie_points(@observations_publish_category_chart_data)

    # Observers (person_ids) who have given at least one observation
    observer_ids = base_scope.distinct.pluck(:observer_id).compact
    @observer_teammates = CompanyTeammate
      .where(organization: company)
      .where(person_id: observer_ids)
      .includes(:person, employment_tenures: { position: { title: :department } })
    teammate_person_ids = @observer_teammates.map(&:person_id).to_set
    external_observer_ids = observer_ids.reject { |pid| teammate_person_ids.include?(pid) }
    @observer_external_people = Person.where(id: external_observer_ids).to_a
    @observation_observers = build_observation_observer_rows(
      observer_teammates: @observer_teammates,
      external_people: @observer_external_people
    )

    # Aggregate kudos / feedback / mixed per observer (load observations with ratings + triggers for sourcing)
    observations_with_bucket = base_scope.includes(:observation_ratings, :observation_trigger).to_a
    @kudos_feedback_mixed_by_observer = Hash.new { |h, k| h[k] = { kudos: 0, feedback: 0, mixed: 0 } }
    observations_with_bucket.each do |obs|
      bucket = obs.kudos_or_feedback_bucket
      @kudos_feedback_mixed_by_observer[obs.observer_id][bucket] += 1
    end
    @observations_type_polarity_chart_data =
      Insights::ObservationsTypePolarityMatrix.call(observations_with_bucket)
    sourcing = Insights::ObservationsSourcingChart.call(observations_with_bucket)
    @observations_sourcing_pie_chart_data = sourcing[:pie]
    @observations_sourcing_total = sourcing[:total]

    # Aggregate count by privacy_level per observer
    @privacy_counts_by_observer = Hash.new { |h, k| h[k] = Hash.new(0) }
    base_scope.pluck(:observer_id, :privacy_level).each do |observer_id, privacy_level|
      @privacy_counts_by_observer[observer_id][privacy_level] += 1
    end

    # Total published unarchived observations per observer (for column and sorting)
    @total_published_unarchived_by_observer = base_scope.group(:observer_id).count

    # All privacy levels for table columns (use enum order)
    @privacy_levels = Observation.privacy_levels.keys
  end

  def who_is_doing_what
    authorize company, :view_observations?

    @organization = company
    active_teammates = CompanyTeammate.where(organization: company).employed
    teammate_person_ids = active_teammates.pluck(:person_id).uniq

    # Pie: active teammates with ≥1 page visit vs without
    person_ids_with_visit = PageVisit.where(person_id: teammate_person_ids).distinct.pluck(:person_id)
    with_visit_count = person_ids_with_visit.size
    without_visit_count = [0, teammate_person_ids.size - with_visit_count].max
    @active_teammates_with_visit = with_visit_count
    @active_teammates_without_visit = without_visit_count

    # Top 30 pages by visit count, grouped by route pattern (not raw teammate-scoped URLs)
    @top_pages = top_pages_grouped_by_pattern(teammate_person_ids)
    @page_visits_by_quarter_chart = Insights::PageVisitsByQuarterChart.call(person_ids: teammate_person_ids)

    # Histogram: each active teammate labeled by department + id, value = total page visits (top 30)
    active_teammates_with_dept = active_teammates
      .includes(:person, employment_tenures: { position: { title: :department } })
    visit_totals_by_person = PageVisit.where(person_id: teammate_person_ids).group(:person_id).sum(:visit_count)
    @teammate_visit_counts = active_teammates_with_dept.map do |tm|
      dept_name = tm.active_employment_tenure&.position&.title&.department&.name.presence || 'No Department'
      label = "#{dept_name} ##{tm.id}"
      count = visit_totals_by_person[tm.person_id].to_i
      { label: label, count: count }
    end.sort_by { |h| -h[:count] }.first(30)

    # Period stats: unique page visits (records with visited_at in range) and unique users
    @period_stats = {}
    [
      [7.days.ago..Time.current, :week],
      [30.days.ago..Time.current, :month],
      [90.days.ago..Time.current, :'90_days']
    ].each do |range, key|
      scope = PageVisit.where(person_id: teammate_person_ids).lifetime.where(visited_at: range)
      @period_stats[key] = {
        unique_page_visits: scope.count,
        unique_users: scope.distinct.count(:person_id)
      }
    end

    prefs_by_person_id = UserPreference.where(person_id: teammate_person_ids).index_by(&:person_id)
    combinations = Hash.new(0)
    weekly_digest_days = Hash.new(0)
    weekly_digest_types = Hash.new(0)
    daily_digest_types = Hash.new(0)
    start_page_key = helpers.start_page_preference_key(company)
    start_pages = ApplicationHelper::START_PAGE_VALUES.index_with { 0 }
    start_pages[ApplicationHelper::START_PAGE_NEVER_SET] = 0
    active_teammates.each do |tm|
      prefs = prefs_by_person_id[tm.person_id] || UserPreference.for_person(tm.person)
      enabled = []
      enabled << 'slack' if prefs.effective_digest_slack(tm) == 'on'
      enabled << 'email' if prefs.effective_digest_email == 'on'
      enabled << 'sms' if prefs.effective_digest_sms(tm.person) == 'on'
      combinations[(enabled.any? ? enabled.join('+') : 'off')] += 1

      day = prefs.preference(:about_me_weekly_day).presence || 'off'
      weekly_digest_days[day] += 1

      one_on_one_on = prefs.weekly_digest_enabled?(:one_on_one_digest_enabled)
      about_me_on = prefs.weekly_digest_enabled?(:about_me_digest_enabled)
      day_selected = day.to_s.match?(/\A[0-6]\z/)
      weekly_digest_category = if !day_selected
                                 'none'
                               elsif one_on_one_on && about_me_on
                                 'both'
                               elsif one_on_one_on
                                 'one_on_one_only'
                               elsif about_me_on
                                 'about_me_only'
                               else
                                 'day_set_no_style'
                               end
      weekly_digest_types[weekly_digest_category] += 1

      gsd_on = prefs.gsd_digest_enabled?
      interesting_things_on = prefs.interesting_things_digest_enabled?
      daily_digest_category = if gsd_on && interesting_things_on
                                'both'
                              elsif interesting_things_on
                                'interesting_things_only'
                              elsif gsd_on
                                'gsd_only'
                              else
                                'none'
                              end
      daily_digest_types[daily_digest_category] += 1

      raw_start_page = prefs.preference(start_page_key)
      start_page_bucket = raw_start_page.presence || ApplicationHelper::START_PAGE_NEVER_SET
      start_pages[start_page_bucket] = start_pages[start_page_bucket].to_i + 1
    end
    @digest_medium_combinations = combinations
    @weekly_digest_day_distribution = weekly_digest_days
    @weekly_digest_type_distribution = weekly_digest_types
    @daily_digest_type_distribution = daily_digest_types
    @start_page_distribution = start_pages

    # Search + Ask OG activity (org-wide) for abuse / engagement monitoring
    @show_ask_og_spend = impersonating?
    @show_search_ask_og_who = policy(company).manage_employment?
    if @show_ask_og_spend
      @ask_og_week_cost_micros = LlmInvocation
        .where(organization_id: company.id, purpose: "ask_og", status: "completed")
        .where(finished_at: 7.days.ago..Time.current)
        .sum(:cost_micros)
        .to_i
    end
    if @show_search_ask_og_who
      @recent_ask_og_sessions = AskOgResult
        .joins(:og_consultation)
        .where(og_consultations: { organization_id: company.id, kind: OgConsultation::KIND_ASK_OG })
        .includes(:ask_og_messages, og_consultation: { triggered_by_teammate: :person })
        .order(created_at: :desc)
        .limit(25)
        .map do |ask|
          messages = ask.ask_og_messages
          {
            id: ask.og_consultation_id,
            query: ask.query,
            teammate_name: ask.og_consultation.triggered_by_teammate&.person&.display_name || "Unknown",
            created_at: ask.created_at,
            user_messages: messages.count { |m| m.user? },
            turn_count: messages.size,
            confirms_count: ask.confirms_count.to_i,
            status: ask.og_consultation.status
          }
        end

      @recent_search_logs = SearchQueryLog
        .recent_for_organization(organization: company, limit: 25)
        .includes(company_teammate: :person)
    else
      @recent_ask_og_sessions = []
      @recent_search_logs = []
    end

    chart_range = 12.weeks.ago.beginning_of_week(:monday)..Time.current
    @search_ask_og_weekly_charts = search_ask_og_weekly_charts(company, chart_range)

    @can_bulk_enable_digests = policy(company).manage_employment?
    @digest_bulk_enable_counts = Digest::BulkEnablePreference.eligible_counts(company: company)
  end

  def bulk_enable_digest
    authorize company, :manage_employment?

    result = Digest::BulkEnablePreference.call(company: company, kind: params[:kind])
    label = bulk_enable_digest_label(result)
    redirect_to organization_insights_who_is_doing_what_path(organization),
                notice: "Turned on #{label} for #{result.enabled_count} #{"teammate".pluralize(result.enabled_count)}."
  rescue ArgumentError
    redirect_to organization_insights_who_is_doing_what_path(organization),
                alert: 'Unknown digest type.'
  end

  def check_ins_progress
    authorize company, :check_ins_health?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)
    @check_ins_progress_chart_data = check_ins_progress_chart_data(company, chart_range)
    @check_ins_progress_by_department_chart_data = check_ins_progress_by_department_chart_data(company, chart_range)
    @department_health_rows = build_department_health_rows(company)
    @sort_by = apply_department_leaderboard_sort
  end

  def acknowledgements
    authorize company, :show?

    @organization = company
    @timeframe = parse_timeframe(params[:timeframe])
    range, @insights_custom_from, @insights_custom_to = insights_date_range_and_custom_fields
    chart_range = range || (52.weeks.ago..Time.current)
    @chart_title_period = insights_chart_title_period(@timeframe, range, chart_range)

    @can_filter_acknowledgements = policy(company).manage_employment?
    apply_acknowledgements_filter_default!
    requested_acknowledgements_filter = params[:teammate_filter].to_s
    @acknowledgements_status_filter = acknowledgements_status_filter_param
    @acknowledgements_filter_grouped_options = acknowledgements_filter_grouped_options if @can_filter_acknowledgements
    @employment_managers_casual_names_for_acknowledgements = employment_managers_casual_names_for_acknowledgements
    teammate_ids = acknowledgements_teammate_ids_for_filter(requested_acknowledgements_filter)
    apply_acknowledgements_filter_authorization!(requested_filter: requested_acknowledgements_filter)

    report = Insights::CheckInAcknowledgementsReport.call(
      organization: company,
      teammate_ids: teammate_ids,
      range: range,
      status_filter: @acknowledgements_status_filter
    )
    @acknowledgement_rows = report[:rows]
    @acknowledgement_counts = report[:counts]
    @acknowledgement_total = report[:total]
    @acknowledgement_filtered_total = report[:filtered_total]
    @acknowledgements_pie_chart_data = report[:pie_chart_data]
  end

  private

  # Sum visit_counts by normalized route pattern so teammate-/resource-scoped URLs roll up.
  # Also counts unique teammates all-time and whose latest visit falls in 30/60/90-day windows.
  def top_pages_grouped_by_pattern(teammate_person_ids)
    totals = Hash.new(0)
    latest_visit_by_pattern_person = Hash.new { |h, pattern| h[pattern] = {} }

    PageVisit
      .where(person_id: teammate_person_ids)
      .pluck(:url, :visit_count, :person_id, :visited_at)
      .each do |url, visit_count, person_id, visited_at|
        pattern = Insights::PageVisitPathNormalizer.call(url)
        totals[pattern] += visit_count.to_i

        current = latest_visit_by_pattern_person[pattern][person_id]
        if visited_at.present? && (current.nil? || visited_at > current)
          latest_visit_by_pattern_person[pattern][person_id] = visited_at
        elsif !latest_visit_by_pattern_person[pattern].key?(person_id)
          latest_visit_by_pattern_person[pattern][person_id] = nil
        end
      end

    window_ends = {
      teammates_visited_30d: 30.days.ago,
      teammates_visited_60d: 60.days.ago,
      teammates_visited_90d: 90.days.ago
    }

    totals
      .sort_by { |_pattern, count| -count }
      .first(30)
      .map do |pattern, count|
        latest_by_person = latest_visit_by_pattern_person[pattern]
        {
          url: pattern,
          visit_count: count,
          page_title: Insights::PageVisitPathNormalizer.label_for(pattern),
          teammates_visited_30d: latest_by_person.count { |_person_id, visited_at| visited_at.present? && visited_at >= window_ends[:teammates_visited_30d] },
          teammates_visited_60d: latest_by_person.count { |_person_id, visited_at| visited_at.present? && visited_at >= window_ends[:teammates_visited_60d] },
          teammates_visited_90d: latest_by_person.count { |_person_id, visited_at| visited_at.present? && visited_at >= window_ends[:teammates_visited_90d] },
          teammates_visited_all_time: latest_by_person.size
        }
      end
  end

  def bulk_enable_digest_label(result)
    if result.kind == 'gsd'
      helpers.company_label_for('get_shit_done', 'Get Shit Done')
    else
      result.label
    end
  end

  def apply_acknowledgements_filter_default!
    return if params[:teammate_filter].present?

    params[:teammate_filter] = "just_me"
  end

  def acknowledgements_status_filter_param
    value = params[:status_filter].to_s
    %w[all acknowledged unacknowledged skipped].include?(value) ? value : "all"
  end

  def acknowledgements_filter_grouped_options
    groups = []
    groups << ["Me", [["Me", "just_me"]]]
    groups << ["All employees", [["All employees", "everyone"]]]

    manager_options = acknowledgements_manager_filter_options
    groups << ["By manager", manager_options] if manager_options.any?

    teammate_options = active_acknowledgements_teammates.map do |tm|
      [tm.person.display_name, "teammate_#{tm.id}"]
    end
    groups << ["Teammates", teammate_options] if teammate_options.any?

    groups
  end

  def acknowledgements_manager_filter_options
    manager_ids = EmploymentTenure
      .where(company: company, ended_at: nil)
      .where.not(manager_teammate_id: nil)
      .distinct
      .pluck(:manager_teammate_id)
    CompanyTeammate.where(id: manager_ids).joins(:person).order("people.last_name ASC, people.first_name ASC").map do |manager|
      ["Managed by #{manager.person.casual_name}", "managed_by_#{manager.id}"]
    end
  end

  # Returns only teammate ids the viewer is allowed to see. Unauthorized broader
  # filters never leak other people's rows — they resolve to just the viewer.
  def acknowledgements_teammate_ids_for_filter(filter)
    case filter.to_s
    when "everyone"
      return unauthorized_acknowledgements_fallback_ids unless @can_filter_acknowledgements

      active_acknowledgements_teammates.pluck(:id)
    when /\Amanaged_by_(\d+)\z/
      return unauthorized_acknowledgements_fallback_ids unless @can_filter_acknowledgements

      manager_id = Regexp.last_match(1).to_i
      EmploymentTenure
        .where(company: company, manager_teammate_id: manager_id, ended_at: nil)
        .pluck(:teammate_id)
    when /\Ateammate_(\d+)\z/
      teammate_id = Regexp.last_match(1).to_i
      if @can_filter_acknowledgements
        active_acknowledgements_teammates.where(id: teammate_id).pluck(:id)
      elsif current_company_teammate&.id == teammate_id
        [teammate_id]
      else
        unauthorized_acknowledgements_fallback_ids
      end
    else
      # just_me (default) — always allowed
      just_me_acknowledgements_teammate_ids
    end
  end

  def just_me_acknowledgements_teammate_ids
    current_company_teammate ? [current_company_teammate.id] : []
  end

  def unauthorized_acknowledgements_fallback_ids
    @acknowledgements_filter_unauthorized = true
    just_me_acknowledgements_teammate_ids
  end

  def apply_acknowledgements_filter_authorization!(requested_filter:)
    if @acknowledgements_filter_unauthorized
      names = @employment_managers_casual_names_for_acknowledgements
      @acknowledgements_notes_access_denied_message =
        if names.any?
          "Only #{names.to_sentence} can view other people's acknowledgements."
        else
          "Only people with Employment Management can view other people's acknowledgements."
        end
      @acknowledgements_filter = "just_me"
      return
    end

    # Without Employment Management the dropdown only offers Me — keep selection in sync
    # even if the URL used teammate_<self> or another allowed self alias.
    if !@can_filter_acknowledgements
      @acknowledgements_filter = "just_me"
      return
    end

    @acknowledgements_filter = requested_filter.presence || "just_me"
  end

  def employment_managers_casual_names_for_acknowledgements
    CompanyTeammate
      .for_organization_hierarchy(company)
      .where(can_manage_employment: true, last_terminated_at: nil)
      .joins(:person)
      .includes(:person)
      .order("people.first_name ASC, people.last_name ASC")
      .filter_map { |tm| tm.person&.casual_name.presence }
  end

  def active_acknowledgements_teammates
    CompanyTeammate
      .for_organization_hierarchy(company)
      .where.not(first_employed_at: nil)
      .where(last_terminated_at: nil)
      .joins(:person)
      .includes(:person)
      .order("people.last_name ASC, people.first_name ASC")
  end

  def search_ask_og_weekly_charts(organization, chart_range)
    week_dates = og_scorecard_week_starts(chart_range)
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }

    search_rows = SearchQueryLog
      .where(organization_id: organization.id, created_at: chart_range)
      .pluck(:company_teammate_id, :created_at)

    ask_rows = AskOgMessage
      .user_messages
      .joins(ask_og_result: :og_consultation)
      .where(og_consultations: { organization_id: organization.id, kind: OgConsultation::KIND_ASK_OG })
      .where(created_at: chart_range)
      .pluck('og_consultations.triggered_by_teammate_id', 'ask_og_messages.created_at')

    volume_series = [
      {
        name: 'Searches',
        data: week_dates.map do |week_start|
          week_end = week_start.end_of_week(:monday).end_of_day
          search_rows.count { |_tid, created_at| created_at.to_date.between?(week_start, week_end.to_date) }
        end
      },
      {
        name: 'Ask OG user messages',
        data: week_dates.map do |week_start|
          week_end = week_start.end_of_week(:monday).end_of_day
          ask_rows.count { |_tid, created_at| created_at.to_date.between?(week_start, week_end.to_date) }
        end
      }
    ]

    people_series = [
      {
        name: 'People who searched or asked OG',
        data: week_dates.map do |week_start|
          week_end = week_start.end_of_week(:monday).end_of_day
          search_ids = search_rows.filter_map do |tid, created_at|
            tid if created_at.to_date.between?(week_start, week_end.to_date)
          end
          ask_ids = ask_rows.filter_map do |tid, created_at|
            tid if created_at.to_date.between?(week_start, week_end.to_date)
          end
          (search_ids | ask_ids).uniq.size
        end
      }
    ]

    {
      categories: categories,
      volume: { categories: categories, series: volume_series },
      people: { categories: categories, series: people_series }
    }
  end

  def og_scorecard_week_starts(chart_range)
    start_date = chart_range.begin.to_date
    end_date = chart_range.end.to_date
    (start_date..end_date).map { |d| d.beginning_of_week(:monday) }.uniq.sort
  end

  def og_scorecard_timeframe_redirect_params
    {
      timeframe: params[:timeframe].presence,
      from: params[:from].presence,
      to: params[:to].presence,
      department_id: Array(params[:department_id]).reject(&:blank?).presence,
      manager_id: Array(params[:manager_id]).reject(&:blank?).presence,
      display: (params[:display].to_s == 'percent' ? 'percent' : nil)
    }.compact
  end

  def build_insight_links
    links = []
    links << { label: 'OG Scorecard', path: organization_insights_og_scorecard_path(organization) } if policy(company).view_observations?
    links << { label: 'Real OG Leaders', path: organization_insights_real_og_leaders_path(organization) } if policy(company).view_observations?
    links << { label: 'Observations', path: organization_insights_observations_path(organization) } if policy(company).view_observations?
    links << { label: 'Who is doing what', path: organization_insights_who_is_doing_what_path(organization) } if policy(company).view_observations?
    links << { label: 'Feedback Requests', path: organization_insights_feedback_requests_path(organization) } if policy(company).view_feedback_requests?
    links << { label: 'OG Consultations', path: organization_insights_og_consultations_path(organization) } if policy(company).show?
    links << { label: 'Seats', path: organization_insights_seats_path(organization) } if policy(company).view_seats?
    links << { label: 'Titles & Positions', path: organization_insights_seats_titles_positions_path(organization) } if policy(company).view_seats?
    links << { label: 'Assignments', path: organization_insights_assignments_path(organization) } if policy(company).view_assignments?
    links << { label: 'Clarity Library', path: organization_insights_clarity_library_path(organization) } if policy(company).clarity_library_health?
    links << { label: 'Abilities', path: organization_insights_abilities_path(organization) } if policy(company).view_abilities?
    links << { label: 'Values', path: organization_insights_values_path(organization) } if policy(company).view_aspirations?
    links << { label: 'Goals', path: organization_insights_goals_path(organization) } if policy(company).view_goals?
    links << { label: 'Prompts', path: organization_insights_prompts_path(organization) } if policy(company).view_prompts?
    links << { label: 'Huddles', path: huddles_review_organization_path(organization) } if policy(organization).show?
    links << { label: 'Check-ins Health', path: organization_check_ins_health_path(organization) } if policy(organization).check_ins_health?
    links << { label: 'Expectations Compliance', path: organization_expectations_compliance_path(organization) } if policy(organization).expectations_compliance?
    links << { label: 'Check-ins Progress', path: organization_insights_check_ins_progress_path(organization) } if policy(organization).check_ins_health?
    links << { label: 'Acknowledgements', path: organization_insights_acknowledgements_path(organization) } if policy(company).show?
    links
  end

  def build_department_health_rows(company)
    active_teammates = CompanyTeammate
      .for_organization_hierarchy(company)
      .where.not(first_employed_at: nil)
      .where(last_terminated_at: nil)
      .includes(employment_tenures: { position: { title: :department } })
      .to_a

    teammate_ids = active_teammates.map(&:id)
    return [] if teammate_ids.empty?

    department_by_teammate = active_teammates.each_with_object({}) do |tm, h|
      h[tm.id] = tm.active_employment_tenure&.position&.title&.department
    end

    records_by_teammate = EngagementHealth::ClarityMetrics.records_by_teammate_id(
      organization: company,
      teammate_ids: teammate_ids
    )

    teammate_ids_by_department = teammate_ids.group_by { |id| department_by_teammate[id] }

    teammate_ids_by_department.map do |department, ids|
      dept_records = ids.flat_map { |id| records_by_teammate[id] || [] }
      build_department_health_row(department, dept_records, ids.size)
    end
  end

  def build_department_health_row(department, dept_records, employee_count)
    department_name = department&.name.presence || 'No Department'
    items = EngagementHealth::ClarityMetrics.clarity_items(dept_records)
    aspiration_items = items.select { |item| item.entity_type == 'Aspiration' }
    assignment_items = items.select { |item| item.entity_type == 'Assignment' }
    position_items = items.select { |item| item.entity_type == 'Position' }
    completion_rate = EngagementHealth::ClarityActionMetrics.breakdown_for_items(items).ok_percentage
    {
      department: department,
      department_name: department_name,
      aspiration_status_counts: EngagementHealth::ClarityMetrics.status_counts_for_items(aspiration_items),
      assignment_status_counts: EngagementHealth::ClarityMetrics.assignment_display_counts_for_items(assignment_items),
      position_status_counts: EngagementHealth::ClarityMetrics.status_counts_for_items(position_items),
      employee_count: employee_count,
      completion_rate: completion_rate
    }
  end

  def apply_department_leaderboard_sort
    sort = params[:sort].to_s
    sort = 'completion_rate' unless %w[name completion_rate].include?(sort)
    if sort == 'completion_rate'
      @department_health_rows.sort_by! { |row| -row[:completion_rate].to_f }
    else
      # Name: A-Z, "No Department" last
      @department_health_rows.sort_by! { |row| [row[:department_name] == 'No Department' ? 1 : 0, row[:department_name]] }
    end
    sort
  end
  
  def load_seat_insights_data!
    seats = Seat.for_organization(company)
    @total_seats = seats.count
    @seats_by_state = seats.group(:state).count

    @seats_by_department = seats
      .joins(title: :department)
      .where.not(titles: { department_id: nil })
      .group('departments.name')
      .count
    @seats_no_department = seats.joins(:title).where(titles: { department_id: nil }).count

    @being_considered_seats_by_department = build_department_breakdown(seats.where(state: :being_considered))
    @open_seats_by_department = build_department_breakdown(seats.where(state: :open))
    @filled_seats_by_department = build_department_breakdown(seats.where(state: :filled))

    @draft_seats_by_department = build_department_breakdown(seats.where(state: :draft))
    @closed_seats_by_department = build_department_breakdown(seats.where(state: :closed))
    @archived_seats_by_department = build_department_breakdown(seats.where(state: :archived))
  end

  def build_department_breakdown(seats_scope)
    result = seats_scope
      .joins(title: :department)
      .where.not(titles: { department_id: nil })
      .group('departments.name')
      .count

    no_dept_count = seats_scope.joins(:title).where(titles: { department_id: nil }).count
    result['No Department'] = no_dept_count if no_dept_count > 0

    result
  end

  def observations_privacy_pie_chart_data_from_scope(base_scope)
    counts = base_scope.group(:privacy_level).count
    Observation.privacy_levels.keys.map do |privacy|
      { name: privacy.to_s.humanize.titleize, y: counts[privacy].to_i }
    end
  end

  def stacked_series_to_pie_points(chart_data)
    return [] unless chart_data.is_a?(Hash) && chart_data[:series].present?

    chart_data[:series].map do |s|
      { name: s[:name].to_s, y: Array(s[:data]).sum(&:to_i) }
    end
  end

  def observations_insights_summary_stats(base_scope)
    obs_subquery = base_scope.except(:order).select(:id)
    rating_scope = ObservationRating.where(observation_id: obs_subquery)
    observer_ids = base_scope.distinct.pluck(:observer_id).compact
    teammate_observer_ids = Insights::ObservationsObserverAffiliation.teammate_person_ids(
      organization: company,
      person_ids: observer_ids
    )
    external_observer_count = observer_ids.count { |pid| !teammate_observer_ids.include?(pid) }

    {
      stories_count: base_scope.count,
      unique_observer_teammates: teammate_observer_ids.size,
      unique_observer_externals: external_observer_count,
      unique_observee_teammates: Observee.where(observation_id: obs_subquery).distinct.count(:teammate_id),
      unique_aspirations_rated: rating_scope.where(rateable_type: 'Aspiration').distinct.count(:rateable_id),
      unique_assignments_rated: rating_scope.where(rateable_type: 'Assignment').distinct.count(:rateable_id),
      unique_abilities_rated: rating_scope.where(rateable_type: 'Ability').distinct.count(:rateable_id)
    }
  end

  def build_observation_observer_rows(observer_teammates:, external_people:)
    teammate_rows = Array(observer_teammates).map do |teammate|
      {
        person_id: teammate.person_id,
        person: teammate.person,
        teammate: teammate,
        external: false,
        department_label: Insights::ObservationsObserverAffiliation.observer_department_label(
          person_id: teammate.person_id,
          teammate: teammate
        )
      }
    end
    external_rows = Array(external_people).map do |person|
      {
        person_id: person.id,
        person: person,
        teammate: nil,
        external: true,
        department_label: Insights::ObservationsObserverAffiliation::EXTERNAL_LABEL
      }
    end
    teammate_rows + external_rows
  end

  def prompts_download_teammate_scope
    base = CompanyTeammate.for_organization_hierarchy(company)
      .where.not(first_employed_at: nil)
      .where(last_terminated_at: nil)

    if policy(company).manage_employment? || current_company_teammate&.can_manage_prompts?
      base
    else
      return base.none unless current_company_teammate
      hierarchy_ids = CompanyTeammate.self_and_reporting_hierarchy(current_company_teammate, company).pluck(:id)
      base.where(id: hierarchy_ids)
    end
  end

  def prompts_answers_chart_series(chart_range)
    # Query from Prompt so joins to company_teammates and prompt_templates are correct
    base_scope = PromptAnswer
      .joins(:prompt)
      .joins('INNER JOIN teammates ON teammates.id = prompts.company_teammate_id')
      .joins('INNER JOIN prompt_templates ON prompt_templates.id = prompts.prompt_template_id')
      .where(prompts: { closed_at: nil })
      .where(teammates: { organization_id: company.id })
      .where(prompt_templates: { company_id: company.id })
      .where("LENGTH(TRIM(COALESCE(prompt_answers.text, ''))) > 10")

    rows = base_scope.pluck('prompt_templates.id', 'prompt_templates.title', 'prompt_answers.created_at')

    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }

    all_templates = PromptTemplate.where(company_id: company.id).ordered
    series = all_templates.map do |template|
      {
        name: template.title,
        data: week_dates.map do |wd|
          week_end = wd.to_time.end_of_week.end_of_day
          rows.count { |id, _title, created_at| id == template.id && created_at && created_at <= week_end }
        end
      }
    end
    { categories: categories, series: series }
  end

  def prompts_teammates_chart_series(chart_range)
    # Prompts (open) that have at least one answer with content, scoped to company
    prompts_with_content = Prompt
      .open
      .joins('INNER JOIN teammates ON teammates.id = prompts.company_teammate_id')
      .joins('INNER JOIN prompt_templates ON prompt_templates.id = prompts.prompt_template_id')
      .where(teammates: { organization_id: company.id })
      .where(prompt_templates: { company_id: company.id })
      .where(id: PromptAnswer.where("LENGTH(TRIM(COALESCE(prompt_answers.text, ''))) > 10").select(:prompt_id))

    rows = prompts_with_content.distinct.pluck('prompt_templates.id', 'prompt_templates.title', 'teammates.id', 'prompts.created_at')

    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }

    all_templates = PromptTemplate.where(company_id: company.id).ordered
    series = all_templates.map do |template|
      {
        name: template.title,
        data: week_dates.map do |wd|
          week_end = wd.to_time.end_of_week.end_of_day
          teammate_ids = rows.select { |tid, _title, teammate_id, created_at| tid == template.id && created_at && created_at <= week_end }.map { |_t, _title, tid, _ca| tid }.uniq
          teammate_ids.size
        end
      }
    end
    { categories: categories, series: series }
  end

  def observations_chart_series_by_privacy(base_scope, chart_range)
    scope = base_scope.where(observed_at: chart_range)
    raw = scope.group(Arel.sql("date_trunc('week', observed_at)::date"), :privacy_level).count
    raw_normalized = raw.each_with_object(Hash.new(0)) { |((w, p), c), h| h[[w.to_s, p]] = c }

    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map { |d| d.beginning_of_week }.uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }
    series = Observation.privacy_levels.keys.map do |privacy|
      {
        name: privacy.to_s.humanize.titleize,
        data: week_dates.map { |wd| raw_normalized[[wd.to_s, privacy]] || 0 }
      }
    end
    { categories: categories, series: series }
  end

  def observations_by_observer_department_chart_series(base_scope, chart_range)
    # Same scope and date (observed_at) as the privacy chart; group by observer's department.
    # Never-hired observers → External; teammates without a dept → No Department.
    affil = Insights::ObservationsObserverAffiliation
    scope = base_scope.where(observed_at: chart_range)
    observation_rows = scope.pluck(:id, :observed_at, :observer_id)

    observer_person_ids = observation_rows.map { |_id, _at, oid| oid }.uniq.compact
    teammate_by_person_id = {}
    if observer_person_ids.any?
      CompanyTeammate
        .where(organization: company, person_id: observer_person_ids)
        .includes(employment_tenures: { position: { title: :department } })
        .find_each do |tm|
          teammate_by_person_id[tm.person_id] = tm
        end
    end

    observation_department = {}
    observation_rows.each do |obs_id, _, observer_id|
      observation_department[obs_id] = affil.observer_department_label(
        person_id: observer_id,
        teammate: observer_id && teammate_by_person_id[observer_id]
      )
    end

    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map { |d| d.beginning_of_week }.uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }

    week_counts = week_dates.map do |week_start|
      week_end_time = (week_start + 6.days).to_time.end_of_day
      week_start_time = week_start.to_time.beginning_of_day
      counts_by_dept = Hash.new(0)
      observation_rows.each do |obs_id, observed_at, _|
        next unless observed_at && observed_at >= week_start_time && observed_at <= week_end_time

        counts_by_dept[observation_department[obs_id]] += 1
      end
      counts_by_dept
    end

    department_names = affil.sort_department_names(week_counts.flat_map(&:keys))
    series = department_names.map do |dept|
      data = week_counts.map { |counts| counts[dept] || 0 }
      { name: dept, data: data }
    end
    { categories: categories, series: series }
  end

  def observations_by_department_chart_series(base_scope, chart_range)
    # Same scope as the privacy chart: published, not soft-deleted, observed_at in chart_range
    scope = base_scope.where(observed_at: chart_range)
    # One row per observation: [observation_id, observed_at] — same date (observed_at) as the chart above
    observation_rows = scope.pluck(:id, :observed_at)

    # Assign each observation to one department (first observee's department) so totals match the top chart
    observation_ids = observation_rows.map(&:first).uniq
    first_teammate_by_observation = {}
    if observation_ids.any?
      Observee
        .where(observation_id: observation_ids)
        .order(:id)
        .pluck(:observation_id, :teammate_id)
        .each { |obs_id, tm_id| first_teammate_by_observation[obs_id] ||= tm_id }
    end

    teammate_ids = first_teammate_by_observation.values.uniq.compact
    department_by_teammate = {}
    if teammate_ids.any?
      CompanyTeammate
        .where(id: teammate_ids)
        .includes(employment_tenures: { position: { title: :department } })
        .find_each do |tm|
          dept = tm.active_employment_tenure&.position&.title&.department&.name.presence || 'No Department'
          department_by_teammate[tm.id] = dept
        end
    end

    observation_department = {}
    observation_rows.each do |obs_id, _|
      tm_id = first_teammate_by_observation[obs_id]
      observation_department[obs_id] = tm_id ? (department_by_teammate[tm_id] || 'No Department') : 'No Department'
    end

    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map { |d| d.beginning_of_week }.uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }

    week_counts = week_dates.map do |week_start|
      week_end_time = (week_start + 6.days).to_time.end_of_day
      week_start_time = week_start.to_time.beginning_of_day
      counts_by_dept = Hash.new(0)
      observation_rows.each do |obs_id, observed_at|
        next unless observed_at && observed_at >= week_start_time && observed_at <= week_end_time

        dept = observation_department[obs_id]
        counts_by_dept[dept] += 1
      end
      counts_by_dept
    end

    department_names = week_counts.flat_map(&:keys).uniq.sort
    series = department_names.map do |dept|
      data = week_counts.map { |counts| counts[dept] || 0 }
      { name: dept, data: data }
    end
    { categories: categories, series: series }
  end

  # Published observations by week of publish date, stacked by journal vs notification channel.
  # Buckets: journal (observer_only); else channel DM if any successful observation_channel;
  # else private message if any successful observation_dm; else no notification.
  def observations_publish_category_chart_series(chart_range)
    return { categories: [], series: [] } unless chart_range

    bucket_defs = [
      [:journal, 'Journal Entries'],
      [:no_notification, 'Published w/o notification'],
      [:channel, 'Published w/ channel notification'],
      [:dm, 'Published w/ private message notification']
    ]

    scope = Observation
      .for_company(company)
      .not_soft_deleted
      .published
      .where(published_at: chart_range)

    rows = scope.pluck(:id, :published_at, :privacy_level)

    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }

    if rows.empty?
      series = bucket_defs.map { |_key, label| { name: label, data: week_dates.map { 0 } } }
      return { categories: categories, series: series }
    end

    obs_ids = rows.map(&:first).uniq
    channel_ids = Notification
      .where(
        notifiable_type: 'Observation',
        notifiable_id: obs_ids,
        notification_type: 'observation_channel',
        status: 'sent_successfully'
      )
      .distinct
      .pluck(:notifiable_id)
      .to_set
    dm_ids = Notification
      .where(
        notifiable_type: 'Observation',
        notifiable_id: obs_ids,
        notification_type: 'observation_dm',
        status: 'sent_successfully'
      )
      .distinct
      .pluck(:notifiable_id)
      .to_set

    categorized = rows.map do |id, _published_at, privacy_level|
      category = if privacy_level.to_s == 'observer_only'
                   :journal
                 elsif channel_ids.include?(id)
                   :channel
                 elsif dm_ids.include?(id)
                   :dm
                 else
                   :no_notification
                 end
      [id, _published_at, category]
    end

    week_bucket_counts = week_dates.map do |week_start|
      week_end_time = (week_start + 6.days).to_time.end_of_day
      week_start_time = week_start.to_time.beginning_of_day
      counts = Hash.new(0)
      categorized.each do |_id, published_at, cat|
        next unless published_at && published_at >= week_start_time && published_at <= week_end_time

        counts[cat] += 1
      end
      counts
    end

    series = bucket_defs.map do |key, label|
      { name: label, data: week_bucket_counts.map { |c| c[key] || 0 } }
    end

    { categories: categories, series: series }
  end

  def feedback_requests_created_chart_series(chart_range)
    scope = FeedbackRequest.where(company: company).where(created_at: chart_range)
    raw = scope.group(Arel.sql("date_trunc('week', created_at)::date")).count
    raw_normalized = raw.transform_keys { |k| k.to_s }

    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map { |d| d.beginning_of_week }.uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }
    data = week_dates.map { |wd| raw_normalized[wd.to_s] || 0 }
    series = [{ name: 'Feedback requests created', data: data }]
    { categories: categories, series: series }
  end

  def og_consultations_scope(range)
    scope = OgConsultation.where(organization_id: company.id)
    scope = scope.where(created_at: range) if range
    scope
  end

  def og_consultations_by_kind_week_chart_series(scope, chart_range)
    raw = scope
      .group(Arel.sql("date_trunc('week', og_consultations.created_at)::date"), :kind)
      .count

    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }

    kinds_present = raw.keys.map { |(_week, kind)| kind }.uniq
    kind_order = OgConsultations::Kinds.kinds
    ordered_kinds = (kind_order & kinds_present) | (kinds_present - kind_order)

    series = ordered_kinds.map do |kind|
      label = OgConsultations::Kinds.known?(kind) ? OgConsultations::Kinds.label_for(kind) : kind.to_s.humanize
      data = week_dates.map do |week|
        raw[[week, kind]] || raw[[week.to_s, kind]] || 0
      end
      { name: label, data: data }
    end

    { categories: categories, series: series }
  end

  def og_consultations_kinds_pie_chart_data(scope)
    counts = scope.group(:kind).count
    counts
      .sort_by { |_kind, count| -count }
      .map do |kind, count|
        label = OgConsultations::Kinds.known?(kind) ? OgConsultations::Kinds.label_for(kind) : kind.to_s.humanize
        { name: label, y: count }
      end
  end

  def og_consultations_status_counts(scope)
    counts = scope.group(:status).count
    OgConsultation::STATUSES.index_with { |status| counts[status].to_i }
  end

  def top_og_consultation_runners_for_insights(scope)
    counts = scope.where.not(triggered_by_teammate_id: nil).group(:triggered_by_teammate_id).count
    top_10 = counts.sort_by { |_, c| -c }.first(10)
    return [] if top_10.blank?

    teammates_by_id = CompanyTeammate
      .where(id: top_10.map(&:first))
      .includes(:person)
      .index_by(&:id)

    top_10.filter_map do |teammate_id, count|
      teammate = teammates_by_id[teammate_id]
      next unless teammate&.person

      { person: teammate.person, company_teammate: teammate, count: count }
    end
  end

  def observations_feelings_pie_chart_data(range)
    scope = Observation
      .for_company(company)
      .not_soft_deleted
      .published
    scope = scope.where(published_at: range) if range

    feeling_counts = scope
      .pluck(:primary_feeling, :secondary_feeling)
      .flatten
      .compact
      .tally

    feeling_counts
      .sort_by { |_feeling, count| -count }
      .map do |feeling, count|
        hydrated = Feelings.hydrate(feeling)
        label = hydrated&.dig(:display).presence || feeling.to_s.humanize
        { name: label, y: count }
      end
  end

  def observations_ratings_pie_chart_data(range)
    scope = ObservationRating
      .joins(:observation)
      .where(observations: { company_id: company.id })
      .merge(Observation.not_soft_deleted.published)
    scope = scope.where(observations: { published_at: range }) if range

    scope
      .group(:rating)
      .count
      .sort_by { |_rating, count| -count }
      .map do |rating, count|
        { name: ObservationRating.display_label(rating), y: count }
      end
  end

  def observations_rating_health_ratios(range)
    scope = ObservationRating
      .joins(:observation)
      .where(observations: { company_id: company.id })
      .merge(Observation.not_soft_deleted.published)
    scope = scope.where(observations: { published_at: range }) if range

    Insights::ObservationsRatingHealth.org_rating_health_ratio_rows(scope.group(:rating).count)
  end

  def feedback_observations_published_chart_series(chart_range)
    scope = Observation
      .for_company(company)
      .not_soft_deleted
      .published
      .where.not(feedback_request_question_id: nil)
      .where(published_at: chart_range)
    raw = scope.group(Arel.sql("date_trunc('week', published_at)::date")).count
    raw_normalized = raw.transform_keys { |k| k.to_s }

    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map { |d| d.beginning_of_week }.uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }
    data = week_dates.map { |wd| raw_normalized[wd.to_s] || 0 }
    series = [{ name: 'Feedback-related observations published', data: data }]
    { categories: categories, series: series }
  end

  def check_ins_progress_chart_data(company, chart_range)
    return { categories: [], series: [] } if chart_range.nil?

    range_start = chart_range.begin
    range_end = chart_range.end

    # Load all check-ins (position, assignment, aspiration) with any completion timestamp in range.
    # Each row: [employee_completed_at, manager_completed_at, official_check_in_completed_at]
    rows = []

    position_scope = PositionCheckIn
      .joins(:company_teammate)
      .where(teammates: { organization_id: company.id })
      .where(
        'position_check_ins.employee_completed_at BETWEEN ? AND ? OR ' \
        'position_check_ins.manager_completed_at BETWEEN ? AND ? OR ' \
        'position_check_ins.official_check_in_completed_at BETWEEN ? AND ?',
        range_start, range_end, range_start, range_end, range_start, range_end
      )
    rows.concat position_scope.pluck(:employee_completed_at, :manager_completed_at, :official_check_in_completed_at)

    assignment_scope = AssignmentCheckIn
      .joins(:assignment)
      .where(assignments: { company_id: company.id })
      .where(
        'assignment_check_ins.employee_completed_at BETWEEN ? AND ? OR ' \
        'assignment_check_ins.manager_completed_at BETWEEN ? AND ? OR ' \
        'assignment_check_ins.official_check_in_completed_at BETWEEN ? AND ?',
        range_start, range_end, range_start, range_end, range_start, range_end
      )
    rows.concat assignment_scope.pluck(:employee_completed_at, :manager_completed_at, :official_check_in_completed_at)

    aspiration_scope = AspirationCheckIn
      .joins(:aspiration)
      .where(aspirations: { company_id: company.id })
      .where(
        'aspiration_check_ins.employee_completed_at BETWEEN ? AND ? OR ' \
        'aspiration_check_ins.manager_completed_at BETWEEN ? AND ? OR ' \
        'aspiration_check_ins.official_check_in_completed_at BETWEEN ? AND ?',
        range_start, range_end, range_start, range_end, range_start, range_end
      )
    rows.concat aspiration_scope.pluck(:employee_completed_at, :manager_completed_at, :official_check_in_completed_at)

    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }

    finalized_data = []
    both_data = []
    manager_only_data = []
    employee_only_data = []

    week_dates.each do |week_start|
      week_end_time = (week_start + 6.days).to_time.end_of_day
      week_start_time = week_start.to_time.beginning_of_day

      finalized = 0
      both = 0
      manager_only = 0
      employee_only = 0

      rows.each do |e_at, m_at, o_at|
        e_in = e_at && e_at >= week_start_time && e_at <= week_end_time
        m_in = m_at && m_at >= week_start_time && m_at <= week_end_time
        o_in = o_at && o_at >= week_start_time && o_at <= week_end_time
        next unless e_in || m_in || o_in

        if o_in
          finalized += 1
        elsif e_in && m_in
          both += 1
        elsif m_in
          manager_only += 1
        elsif e_in
          employee_only += 1
        end
      end

      finalized_data << finalized
      both_data << both
      manager_only_data << manager_only
      employee_only_data << employee_only
    end

    series = [
      { name: 'Employee only', data: employee_only_data },
      { name: 'Manager only', data: manager_only_data },
      { name: 'Both completed', data: both_data },
      { name: 'Finalized', data: finalized_data }
    ]
    { categories: categories, series: series }
  end

  def check_ins_progress_by_department_chart_data(company, chart_range)
    return { categories: [], series: [] } if chart_range.nil?

    range_start = chart_range.begin
    range_end = chart_range.end

    # Rows: [teammate_id, employee_completed_at, manager_completed_at, official_check_in_completed_at]
    rows = []

    position_scope = PositionCheckIn
      .joins(:company_teammate)
      .where(teammates: { organization_id: company.id })
      .where(
        'position_check_ins.employee_completed_at BETWEEN ? AND ? OR ' \
        'position_check_ins.manager_completed_at BETWEEN ? AND ? OR ' \
        'position_check_ins.official_check_in_completed_at BETWEEN ? AND ?',
        range_start, range_end, range_start, range_end, range_start, range_end
      )
    rows.concat position_scope.pluck(:teammate_id, :employee_completed_at, :manager_completed_at, :official_check_in_completed_at)

    assignment_scope = AssignmentCheckIn
      .joins(:assignment)
      .where(assignments: { company_id: company.id })
      .where(
        'assignment_check_ins.employee_completed_at BETWEEN ? AND ? OR ' \
        'assignment_check_ins.manager_completed_at BETWEEN ? AND ? OR ' \
        'assignment_check_ins.official_check_in_completed_at BETWEEN ? AND ?',
        range_start, range_end, range_start, range_end, range_start, range_end
      )
    rows.concat assignment_scope.pluck(:teammate_id, :employee_completed_at, :manager_completed_at, :official_check_in_completed_at)

    aspiration_scope = AspirationCheckIn
      .joins(:aspiration)
      .where(aspirations: { company_id: company.id })
      .where(
        'aspiration_check_ins.employee_completed_at BETWEEN ? AND ? OR ' \
        'aspiration_check_ins.manager_completed_at BETWEEN ? AND ? OR ' \
        'aspiration_check_ins.official_check_in_completed_at BETWEEN ? AND ?',
        range_start, range_end, range_start, range_end, range_start, range_end
      )
    rows.concat aspiration_scope.pluck(:teammate_id, :employee_completed_at, :manager_completed_at, :official_check_in_completed_at)

    teammate_ids = rows.map(&:first).uniq.compact
    department_by_teammate = {}
    if teammate_ids.any?
      CompanyTeammate
        .where(id: teammate_ids)
        .includes(employment_tenures: { position: { title: :department } })
        .find_each do |tm|
          dept = tm.active_employment_tenure&.position&.title&.department&.name.presence || 'No Department'
          department_by_teammate[tm.id] = dept
        end
    end

    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }

    # For each week, count check-ins with activity that week by department
    week_counts = week_dates.map do |week_start|
      week_end_time = (week_start + 6.days).to_time.end_of_day
      week_start_time = week_start.to_time.beginning_of_day
      counts_by_dept = Hash.new(0)
      rows.each do |teammate_id, e_at, m_at, o_at|
        e_in = e_at && e_at >= week_start_time && e_at <= week_end_time
        m_in = m_at && m_at >= week_start_time && m_at <= week_end_time
        o_in = o_at && o_at >= week_start_time && o_at <= week_end_time
        next unless e_in || m_in || o_in

        dept = department_by_teammate[teammate_id] || 'No Department'
        counts_by_dept[dept] += 1
      end
      counts_by_dept
    end

    department_names = week_counts.flat_map(&:keys).uniq.sort
    series = department_names.map do |dept|
      data = week_counts.map { |counts| counts[dept] || 0 }
      { name: dept, data: data }
    end
    { categories: categories, series: series }
  end

  def top_feedback_givers_for_insights(range)
    scope = Observation
      .for_company(company)
      .not_soft_deleted
      .published
      .where.not(feedback_request_question_id: nil)
    scope = scope.where(published_at: range) if range
    counts = scope.group(:observer_id).count
    top_10 = counts.sort_by { |_, c| -c }.first(10)
    return [] if top_10.blank?

    persons_by_id = Person.where(id: top_10.map(&:first)).index_by(&:id)
    teammate_by_person_id = CompanyTeammate
      .where(organization: company, person_id: top_10.map(&:first))
      .index_by(&:person_id)
    top_10.filter_map do |observer_id, count|
      person = persons_by_id[observer_id]
      next unless person

      { person: person, company_teammate: teammate_by_person_id[observer_id], count: count }
    end
  end

  def top_assignments_feedback_requested_for_insights(range)
    scope = FeedbackRequestQuestion
      .joins(:feedback_request)
      .where(feedback_requests: { company_id: company.id }, rateable_type: 'Assignment')
      .where.not(rateable_id: nil)
    scope = scope.where(feedback_requests: { created_at: range }) if range
    counts = scope.group(:rateable_id).count
    top_10 = counts.sort_by { |_, c| -c }.first(10)
    return [] if top_10.blank?

    assignments_by_id = Assignment.where(id: top_10.map(&:first)).index_by(&:id)
    top_10.map { |rateable_id, count| { assignment: assignments_by_id[rateable_id], count: count } }.select { |h| h[:assignment].present? }
  end

  def top_abilities_feedback_requested_for_insights(range)
    scope = FeedbackRequestQuestion
      .joins(:feedback_request)
      .where(feedback_requests: { company_id: company.id }, rateable_type: 'Ability')
      .where.not(rateable_id: nil)
    scope = scope.where(feedback_requests: { created_at: range }) if range
    counts = scope.group(:rateable_id).count
    top_10 = counts.sort_by { |_, c| -c }.first(10)
    return [] if top_10.blank?

    abilities_by_id = Ability.where(id: top_10.map(&:first)).index_by(&:id)
    top_10.map { |rateable_id, count| { ability: abilities_by_id[rateable_id], count: count } }.select { |h| h[:ability].present? }
  end

  def goals_base_scope
    Goal.where(company: company).where(deleted_at: nil)
  end

  def goals_network_graph_data
    base = Goal
      .where(company: company, deleted_at: nil, privacy_level: 'everyone_in_company')
    active_goals = base.active
    recently_completed = base
      .where(completed_at: 90.days.ago..Time.current)
    goal_ids = (active_goals.pluck(:id) + recently_completed.pluck(:id)).uniq
    return [[], []] if goal_ids.empty?

    links = GoalLink
      .where(parent_id: goal_ids, child_id: goal_ids)
      .includes(:parent, :child)
    goals = Goal
      .where(id: goal_ids)
      .includes(:owner, :creator)
      .order(:title)
    [goals, links]
  end

  # --- Assignments insights chart data ---

  def assignments_outcomes_distribution_chart_data(assignments_scope)
    counts = assignments_scope.left_joins(:assignment_outcomes).group(:id).count('assignment_outcomes.id')
    histogram = counts.values.tally.sort_by { |k, _| k }.to_h
    max_n = histogram.keys.max || 0
    categories = (0..max_n).to_a.map(&:to_s)
    data = categories.map { |n| histogram[n.to_i] || 0 }
    { categories: categories, series: [{ name: 'Assignments', data: data }] }
  end

  def assignments_positions_distribution_chart_data(assignments_scope)
    required = assignments_scope.joins(:position_assignments).where(position_assignments: { assignment_type: 'required' }).group(:id).count
    suggested = assignments_scope.joins(:position_assignments).where(position_assignments: { assignment_type: 'suggested' }).group(:id).count
    required_hist = required.values.tally
    suggested_hist = suggested.values.tally
    max_n = (required_hist.keys + suggested_hist.keys).max || 0
    categories = (0..max_n).to_a.map(&:to_s)
    required_data = categories.map { |n| required_hist[n.to_i] || 0 }
    suggested_data = categories.map { |n| suggested_hist[n.to_i] || 0 }
    {
      categories: categories,
      series: [
        { name: 'Requirement', data: required_data },
        { name: 'Suggested', data: suggested_data }
      ]
    }
  end

  def assignments_updated_chart_data(company, chart_range)
    return { categories: [], series: [] } if chart_range.nil?
    assignment_ids = Assignment.unarchived.for_company(company).pluck(:id)
    return { categories: [], series: [] } if assignment_ids.empty?
    scope = PaperTrail::Version.where(item_type: 'Assignment', item_id: assignment_ids, event: 'update').where(created_at: chart_range)
    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }
    data = week_dates.map do |wd|
      week_start = wd.to_time
      week_end = wd.to_time.end_of_week.end_of_day
      scope.where(created_at: week_start..week_end).distinct.count(:item_id)
    end
    series = [{ name: 'Assignments updated', data: data }]
    { categories: categories, series: series }
  end

  def assignments_finalized_check_ins_chart_data(company, chart_range)
    return { categories: [], series: [] } if chart_range.nil?
    base = AssignmentCheckIn.joins(:assignment).where(assignments: { company_id: company.id }).closed.where(official_check_in_completed_at: chart_range)
    raw = base.group(Arel.sql("date_trunc('week', official_check_in_completed_at)::date"), :official_rating).count
    raw_normalized = raw.each_with_object(Hash.new(0)) { |((w, r), c), h| h[[w.to_s, r]] = c }
    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }
    rating_order = %w[working_to_meet meeting exceeding]
    series = rating_order.map do |rating|
      {
        name: rating.humanize.titleize,
        data: week_dates.map { |wd| raw_normalized[[wd.to_s, rating]] || 0 }
      }
    end
    { categories: categories, series: series }
  end

  def assignments_observation_ratings_chart_data(company, chart_range)
    return { categories: [], series: [] } if chart_range.nil?
    base = ObservationRating
      .joins(:observation)
      .where(rateable_type: 'Assignment')
      .where(observations: { company_id: company.id })
      .merge(Observation.not_soft_deleted.published)
      .where(observations: { published_at: chart_range })
    raw = base.group(Arel.sql("date_trunc('week', observations.published_at)::date"), :rating).count
    raw_normalized = raw.each_with_object(Hash.new(0)) { |((w, r), c), h| h[[w.to_s, r]] = c }
    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }
    rating_order = %w[strongly_agree agree disagree strongly_disagree]
    series = rating_order.map do |rating|
      {
        name: ObservationRating.display_label(rating),
        data: week_dates.map { |wd| raw_normalized[[wd.to_s, rating]] || 0 }
      }
    end
    { categories: categories, series: series }
  end

  def clarity_library_status_over_time_chart_data(rows)
    {
      categories: rows.map { |r| r[:week_end].strftime("%b %d, %Y") },
      series: [
        { name: "Healthy", data: rows.map { |r| r[:healthy] } },
        { name: "Warning", data: rows.map { |r| r[:warning] } },
        { name: "Needs Attention", data: rows.map { |r| r[:needs_attention] } }
      ]
    }
  end

  def clarity_library_kind_distribution_chart_data(rows)
    {
      categories: rows.map { |r| r[:title] },
      series: [
        { name: "Healthy", data: rows.map { |r| r[:healthy] } },
        { name: "Warning", data: rows.map { |r| r[:warning] } },
        { name: "Needs Attention", data: rows.map { |r| r[:needs_attention] } }
      ]
    }
  end

  # --- Abilities insights chart data ---

  def abilities_milestones_distribution_chart_data(abilities_scope)
    rows = abilities_scope.pluck(:milestone_1_description, :milestone_2_description, :milestone_3_description, :milestone_4_description, :milestone_5_description)
    counts = rows.map { |row| row.count { |x| x.present? } }
    histogram = counts.tally
    max_n = histogram.keys.max || 0
    categories = (0..max_n).to_a.map(&:to_s)
    data = categories.map { |n| histogram[n.to_i] || 0 }
    { categories: categories, series: [{ name: 'Abilities', data: data }] }
  end

  def abilities_assignments_per_milestone_chart_data(abilities_scope)
    ability_ids = abilities_scope.pluck(:id)
    return { categories: ['0'], series: (1..5).map { |ml| { name: "Milestone #{ml}", data: [0] } } } if ability_ids.empty?

    aa_counts = AssignmentAbility.where(ability_id: ability_ids).group(:ability_id, :milestone_level).count
    max_n = 0
    (1..5).each do |ml|
      ability_ids.each do |aid|
        c = aa_counts[[aid, ml]] || 0
        max_n = c if c > max_n
      end
    end
    categories = (0..max_n).to_a.map(&:to_s)
    series = (1..5).map do |ml|
      hist = ability_ids.each_with_object(Hash.new(0)) { |aid, h| h[aa_counts[[aid, ml]] || 0] += 1 }
      { name: "Milestone #{ml}", data: categories.map { |k| hist[k.to_i] || 0 } }
    end
    { categories: categories, series: series }
  end

  def abilities_updated_chart_data(company, chart_range)
    return { categories: [], series: [] } if chart_range.nil?
    ability_ids = Ability.unarchived.for_company(company).pluck(:id)
    return { categories: [], series: [] } if ability_ids.empty?
    scope = PaperTrail::Version.where(item_type: 'Ability', item_id: ability_ids, event: 'update').where(created_at: chart_range)
    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }
    data = week_dates.map do |wd|
      week_start = wd.to_time
      week_end = wd.to_time.end_of_week.end_of_day
      scope.where(created_at: week_start..week_end).distinct.count(:item_id)
    end
    series = [{ name: 'Abilities updated', data: data }]
    { categories: categories, series: series }
  end

  def abilities_milestones_earned_chart_data(company, chart_range)
    return { categories: [], series: [] } if chart_range.nil?
    date_range = chart_range.begin.to_date..chart_range.end.to_date
    base = TeammateMilestone
      .joins(:ability)
      .where(abilities: { company_id: company.id })
      .where(attained_at: date_range)
    raw = base.group(Arel.sql("date_trunc('week', teammate_milestones.attained_at)::date"), :milestone_level).count
    raw_normalized = raw.each_with_object(Hash.new(0)) { |((w, ml), c), h| h[[w.to_s, ml]] = c }
    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }
    series = (1..5).map do |ml|
      {
        name: "Milestone #{ml}",
        data: week_dates.map { |wd| raw_normalized[[wd.to_s, ml]] || 0 }
      }
    end
    { categories: categories, series: series }
  end

  def abilities_observation_ratings_chart_data(company, chart_range)
    return { categories: [], series: [] } if chart_range.nil?
    base = ObservationRating
      .joins(:observation)
      .where(rateable_type: 'Ability')
      .where(observations: { company_id: company.id })
      .merge(Observation.not_soft_deleted.published)
      .where(observations: { published_at: chart_range })
    raw = base.group(Arel.sql("date_trunc('week', observations.published_at)::date"), :rating).count
    raw_normalized = raw.each_with_object(Hash.new(0)) { |((w, r), c), h| h[[w.to_s, r]] = c }
    end_date = chart_range.end.to_date
    start_date = chart_range.begin.to_date
    week_dates = (start_date..end_date).to_a.map(&:beginning_of_week).uniq.sort
    categories = week_dates.map { |w| w.strftime('%b %d, %Y') }
    rating_order = %w[strongly_agree agree disagree strongly_disagree]
    series = rating_order.map do |rating|
      {
        name: ObservationRating.display_label(rating),
        data: week_dates.map { |wd| raw_normalized[[wd.to_s, rating]] || 0 }
      }
    end
    { categories: categories, series: series }
  end
end
