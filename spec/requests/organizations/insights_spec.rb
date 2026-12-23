require 'rails_helper'

RSpec.describe 'Organizations::Insights', type: :request do
  let(:person) { create(:person) }
  let(:organization) { create(:organization) }
  let(:teammate) do
    ct = person.company_teammates.find_by!(organization: organization)
    ct.update!(first_employed_at: 1.year.ago) if ct.first_employed_at.nil?
    ct
  end

  before do
    sign_in_as_teammate_for_request(person, organization)
    allow_any_instance_of(OrganizationPolicy).to receive(:view_observations?).and_return(true)
  end

  describe 'GET /organizations/:organization_id/insights (index)' do
    it 'returns http success' do
      get organization_insights_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders Insights Directory with series switcher, page help, and object-grouped links' do
      get organization_insights_path(organization)
      expect(response.body).to include('Insights Directory')
      expect(response.body).to include('insightsDirectoryPageHelp')
      expect(response.body).to include('Switch Insights page')
      expect(response.body).to include('Overall')
      expect(response.body).to include('OG Scorecard')
      expect(response.body).to include('Real OG Leaders')
      expect(response.body).to include('Acknowledgements')
      expect(response.body).not_to include(organization_expectations_compliance_path(organization))
      expect(response.body).not_to include(organization_check_ins_acknowledgement_nudges_path(organization))
    end
  end

  describe 'GET /organizations/:organization_id/insights/real_og_leaders' do
    it 'returns http success' do
      get organization_insights_real_og_leaders_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders Real OG Leaders with timeframe filters and empty state' do
      get organization_insights_real_og_leaders_path(organization)
      expect(response.body).to include('Real OG Leaders')
      expect(response.body).to include('Last 90 days')
      expect(response.body).to include('Last Year')
      expect(response.body).to include('All-Time')
      expect(response.body).to include('Custom')
      expect(response.body).to include('Kudos')
      expect(response.body).to include('Constructive feedback')
      expect(response.body).to include('OGOs')
      expect(response.body).to include('Goals')
      expect(response.body).to include('No qualifying OGOs in this timeframe')
    end

    it 'renders Goals board when board=goals' do
      get organization_insights_real_og_leaders_path(organization, board: 'goals')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Confidence checks')
      expect(response.body).to include('Connected')
      expect(response.body).to include('Completed')
      expect(response.body).to include('No qualifying goal activity in this timeframe')
    end

    it 'renders Shared goals board when board=org_goals' do
      get organization_insights_real_og_leaders_path(organization, board: 'org_goals')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Shared goals')
      expect(response.body).to include('Confidence checks')
      expect(response.body).to include('No qualifying shared goal activity in this timeframe')
    end

    it 'renders Check-ins board by department sorted by % clear' do
      get organization_insights_real_og_leaders_path(organization, board: 'check_ins')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Check-ins')
      expect(response.body).to include('Aggregated Gruuv Health Required Clarity by department')
      expect(response.body).to include('% clear')
      expect(response.body).to include('Sorted by')
      expect(response.body).not_to include('Sort by')
    end

    it 'renders Feedback requests board when board=feedback_requests' do
      get organization_insights_real_og_leaders_path(organization, board: 'feedback_requests')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('360° Feedback Requests')
      expect(response.body).to include('Requested about')
      expect(response.body).to include('Sent a request')
      expect(response.body).to include('Received a request')
      expect(response.body).to include('Completed a request')
      expect(response.body).to include('No qualifying feedback-request activity in this timeframe')
    end

    it 'returns success with timeframe=custom and from/to dates' do
      get organization_insights_real_og_leaders_path(
        organization,
        timeframe: 'custom',
        from: 30.days.ago.to_date.iso8601,
        to: Time.zone.today.iso8601
      )
      expect(response).to have_http_status(:success)
    end
  end

  describe 'GET /organizations/:organization_id/insights/who_is_doing_what' do
    it 'returns http success' do
      get organization_insights_who_is_doing_what_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders Who is doing what insights page with pie, top pages, histogram, and period stats' do
      get organization_insights_who_is_doing_what_path(organization)
      expect(response.body).to include('Insights: Who is doing what')
      expect(response.body).to include('Active teammates (has page visit vs has not)')
      expect(response.body).to include('Top 30 pages by visit count')
      expect(response.body).to include('Grouped by page pattern')
      expect(response.body).to include('Visit count is all-time')
      expect(response.body).to include('last 30, 60, or 90 days')
      expect(response.body).to include('Page visits by teammate')
      expect(response.body).to include('Unique page visits and users by period')
      expect(response.body).to include('who-is-doing-what-pie-chart')
      expect(response.body).to include('Digest configuration coverage')
      expect(response.body).to include('who-is-doing-what-weekly-digest-day-chart')
      expect(response.body).to include('who-is-doing-what-weekly-digest-type-chart')
      expect(response.body).to include('who-is-doing-what-daily-digest-type-chart')
      expect(response.body).to include('who-is-doing-what-digest-medium-chart')
      expect(response.body).to include('Turning on Interesting Things for')
      expect(response.body).to include('Turning on')
      expect(response.body).to include('for')
      expect(response.body).to include('1:1 guide for')
      expect(response.body).to include('Weekly digest day of week')
      expect(response.body).to include('1:1 guide vs About Me')
      expect(response.body).to include('Interesting Things vs GSD')
      expect(response.body).to include('Digest mediums (Slack / SMS / Email)')
      expect(response.body).to include('Past 7 days')
      expect(response.body).to include('Past 30 days')
      expect(response.body).to include('Past 90 days')
      expect(response.body).to include('Page visits quarter over quarter')
    end

    it 'renders the quarterly page visits chart when active teammates have visits' do
      teammate
      create(:page_visit, person: person, url: "/organizations/#{organization.id}/goals", visit_count: 4, visited_at: 1.hour.ago)

      get organization_insights_who_is_doing_what_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('who-is-doing-what-quarterly-pages-chart')
      expect(response.body).to include('Pages visited by')
      expect(response.body).to include(PageVisit.quarter_label(PageVisit.quarter_start_for(Time.current)))
    end

    context 'search and Ask OG detail tables' do
      before do
        allow_any_instance_of(OrganizationPolicy).to receive(:manage_employment?).and_return(can_manage_employment)
      end

      context 'when viewer can manage employment' do
        let(:can_manage_employment) { true }

        it 'shows recent search and Ask OG session tables' do
          get organization_insights_who_is_doing_what_path(organization)

          expect(response.body).to include('Recent searches (org-wide)')
          expect(response.body).to include('Recent Ask OG sessions (org-wide)')
        end

        it 'shows enabled bulk-enable digest buttons without the warning icon' do
          get organization_insights_who_is_doing_what_path(organization)

          expect(response.body).to include('Turning on Interesting Things for')
          expect(response.body).not_to include('Requires permission to manage employment to turn digests on for teammates.')
        end
      end

      context 'when viewer cannot manage employment' do
        let(:can_manage_employment) { false }

        it 'hides recent search and Ask OG session tables' do
          get organization_insights_who_is_doing_what_path(organization)

          expect(response.body).to include('Search & Ask OG activity')
          expect(response.body).not_to include('Recent searches (org-wide)')
          expect(response.body).not_to include('Recent Ask OG sessions (org-wide)')
        end

        it 'shows disabled bulk-enable digest buttons with the warning icon tooltip' do
          get organization_insights_who_is_doing_what_path(organization)

          expect(response.body).to include('Turning on Interesting Things for')
          expect(response.body).to include('Requires permission to manage employment to turn digests on for teammates.')
          expect(response.body).to include('bi-exclamation-triangle')
        end
      end
    end

    describe 'POST /organizations/:organization_id/insights/who_is_doing_what/bulk_enable_digest' do
      before do
        allow_any_instance_of(OrganizationPolicy).to receive(:manage_employment?).and_return(can_manage_employment)
      end

      context 'when viewer can manage employment' do
        let(:can_manage_employment) { true }

        it 'turns on Interesting Things for eligible teammates and redirects' do
          expect(teammate).to be_present
          expect(UserPreference.for_person(person).interesting_things_digest_enabled?).to be(false)

          post organization_insights_who_is_doing_what_bulk_enable_digest_path(organization, kind: 'interesting_things')

          expect(response).to redirect_to(organization_insights_who_is_doing_what_path(organization))
          follow_redirect!
          expect(response.body).to include('Turned on Interesting Things for 1 teammate')
          expect(UserPreference.for_person(person).interesting_things_digest_enabled?).to be(true)
          expect(UserPreference.for_person(person).digest_explicitly_set?('interesting_things_digest_enabled')).to be(false)
        end

        it 'does not turn on digests for teammates who explicitly turned them off' do
          expect(teammate).to be_present
          UserPreference.for_person(person).record_digest_toggle!('gsd_digest_enabled', 'off')

          post organization_insights_who_is_doing_what_bulk_enable_digest_path(organization, kind: 'gsd')

          expect(UserPreference.for_person(person).gsd_digest_enabled?).to be(false)
        end
      end

      context 'when viewer cannot manage employment' do
        let(:can_manage_employment) { false }

        it 'denies the action' do
          expect(teammate).to be_present
          post organization_insights_who_is_doing_what_bulk_enable_digest_path(organization, kind: 'interesting_things')

          expect(response).to have_http_status(:redirect)
          expect(UserPreference.for_person(person).interesting_things_digest_enabled?).to be(false)
        end
      end
    end
  end

  describe 'GET /organizations/:organization_id/insights/observations' do
    it 'returns http success' do
      get organization_insights_observations_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders observations insights page with charts and tables' do
      get organization_insights_observations_path(organization)
      expect(response.body).to include('Insights: Observations')
      expect(response.body).to include('Switch object')
      expect(response.body).to include('Switch page type')
      expect(response.body).to include('Last week\'s OGO announcement')
      expect(response.body).to include('weekly-ogo-announcement')
      expect(response.body).to include('Exact Slack messaging')
      expect(response.body.index('weekly-ogo-announcement')).to be < response.body.index('Last 90 days')
      expect(response.body).to include('Published observations by journal and notifications')
      expect(response.body).to include('observations-publish-category-chart')
      expect(response.body).to include('observations-publish-category-pie-chart')
      expect(response.body).to include('Observations Kudos vs Feedback')
      expect(response.body).to include('Observations Sharing')
      expect(response.body).to include('observations-by-privacy-chart')
      expect(response.body).to include('observations-by-privacy-pie-chart')
      expect(response.body).to include('observations-by-observer-affiliation-chart')
      expect(response.body).to include('observations-by-observer-affiliation-pie-chart')
      expect(response.body).to include('Observations by Internal vs External observers')
      expect(response.body).to include('observations-by-observer-department-chart')
      expect(response.body).to include('observations-by-observer-department-pie-chart')
      expect(response.body).to include('observations-by-observee-department-pie-chart')
      expect(response.body).to include("Observations by observer's department")
      expect(response.body).to include('observations-by-department-chart')
      expect(response.body).to include("Observations by observee's department")
      expect(response.body).to include('Observation type × rating polarity')
      expect(response.body).to include('observations-type-polarity-heatmap')
      expect(response.body).to include('Rating polarity by observation type')
      expect(response.body).to include('observations-type-polarity-stacked')
      expect(response.body).to include('Observations by source')
      expect(response.body).to include('observations-sourcing-pie-chart')
    end

    it 'includes timeframe filter links (Last 90 days, Last Year, All-Time, Custom)' do
      get organization_insights_observations_path(organization)
      expect(response.body).to include('Last 90 days')
      expect(response.body).to include('Last Year')
      expect(response.body).to include('All-Time')
      expect(response.body).to include('Custom')
    end

    it 'returns success with timeframe=custom and from/to dates' do
      get organization_insights_observations_path(
        organization,
        timeframe: 'custom',
        from: 30.days.ago.to_date.iso8601,
        to: Time.zone.today.iso8601
      )
      expect(response).to have_http_status(:success)
      expect(response.body).to include('In this timeframe:')
      expect(response.body).to include('observation-based stories')
    end

    it 'returns success with timeframe=year' do
      get organization_insights_observations_path(organization, timeframe: 'year')
      expect(response).to have_http_status(:success)
    end

    it 'includes Values counts download button' do
      get organization_insights_observations_path(organization)
      expect(response.body).to include('Values counts')
      expect(response.body).to include('observations/values_counts/download')
    end

    it 'summarizes external observers separately and lists them in observer tables' do
      outsider = create(:person, first_name: 'Pat', last_name: 'Guest')
      create(:observation,
        company: organization,
        observer: outsider,
        published_at: 1.day.ago,
        observed_at: 1.day.ago,
        deleted_at: nil,
        privacy_level: :public_to_company,
        story: 'External insights guest story'
      )

      get organization_insights_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('external person')
      expect(response.body).to include('Pat')
      expect(response.body).to include(organization_external_person_path(organization, outsider))
      expect(response.body).to include('Observer')
    end
  end

  describe 'GET /organizations/:organization_id/insights/observations/values_counts/download' do
    before do
      allow_any_instance_of(OrganizationPolicy).to receive(:view_observations?).and_return(true)
    end

    it 'returns CSV with identifier and value count headers' do
      get organization_insights_observations_values_counts_download_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.content_type).to include('text/csv')
      expect(response.body).to include('all_names_display_name')
      expect(response.body).to include('email')
      expect(response.body).to include('OGO URL')
      expect(response.body).to include('department')
    end

    it 'sets Content-Disposition to attachment with filename' do
      get organization_insights_observations_values_counts_download_path(organization)
      expect(response.headers['Content-Disposition']).to match(/attachment.*observation_values_counts_.*\.csv/)
    end
  end

  describe 'GET /organizations/:organization_id/insights/og_scorecard' do
    it 'returns http success' do
      get organization_insights_og_scorecard_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders scorecard table, timeframe controls, and column headers' do
      get organization_insights_og_scorecard_path(organization)
      expect(response.body).to include('Insights: OG Scorecard')
      expect(response.body).to include('Last 6-week average')
      expect(response.body).to include('Yellow threshold')
      expect(response.body).to include('Green threshold')
      expect(response.body).to include('More or less is better')
      expect(response.body).to include('Teammates')
      expect(response.body).to include('Observations')
      expect(response.body).to include(organization_observations_health_path(organization))
      expect(response.body).to include('published an OGO this week')
      expect(response.body).to include('published an OGO all-time')
      expect(response.body).to include('observees in an OGO this week')
      expect(response.body).to include('observees in an OGO all-time')
      expect(response.body).not_to include('within 30 days of this week')
      expect(response.body).to include('Check-ins')
      expect(response.body).to include(organization_check_ins_health_path(organization))
      expect(response.body).to include('Ability Milestones')
      expect(response.body).to include(organization_milestones_health_path(organization))
      expect(response.body).to include('Goals')
      expect(response.body).to include(organization_goals_health_path(organization))
      expect(response.body).to include('Teammates with a completed goal in the past 90 days')
      expect(response.body).to include('Teammates with a completed and hit goal in the past 90 days')
      expect(response.body).to include('bi-heart-pulse')
      expect(response.body).not_to match(/og-scorecard-metric-cell[^>]*>\s*Metric/)
      expect(response.body).to include('Aspirational Value')
      expect(response.body).to include('Last 90 days')
      expect(response.body).to include('Last Year')
      expect(response.body).to include('All-Time')
      expect(response.body).to include('Custom')
      expect(response.body).to include('Show real values')
      expect(response.body).to include('Show percentage of teammates')
      expect(response.body).to include('Show Yellow / Green thresholds and')
      expect(response.body).to include('More or less is better')
      expect(response.body).to include('in the table')
      expect(response.body).to include('og-scorecard--thresholds-hidden')
      expect(response.body).to match(/data-controller=["']og-scorecard-thresholds["']/)
      expect(response.body).not_to include('og-scorecard-popover-source')
    end

    it 'shows percentages for unique-teammate rows when display=percent' do
      create(:teammate, organization: organization, first_employed_at: 1.year.ago, last_terminated_at: nil)

      get organization_insights_og_scorecard_path(organization, display: 'percent', timeframe: '90_days')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('display=percent')
      # Active teammates stay absolute; percent-capable cells use % suffix
      expect(response.body).to match(/of \d+ teammates \(\d+%\)/)
      expect(response.body).to include('%')
    end

    it 'renders department and managed-by filter controls' do
      get organization_insights_og_scorecard_path(organization)
      expect(response.body).to include('Department')
      expect(response.body).to include('Those managed by')
      expect(response.body).to include('Apply filters')
      expect(response.body).to include('ogScorecardFiltersCollapse')
      expect(response.body).to include('bi-chevron-down')
      expect(response.body).to include('All teammates')
    end

    it 'returns success with department and manager filters' do
      get organization_insights_og_scorecard_path(
        organization,
        department_id: ['none'],
        manager_id: ['just_me']
      )
      expect(response).to have_http_status(:success)
      expect(response.body).to include('No department')
      expect(response.body).to include('Just Me')
    end
  end

  describe 'PATCH /organizations/:organization_id/insights/og_scorecard/thresholds' do
    before do
      allow_any_instance_of(OrganizationPolicy).to receive(:customize_company?).and_return(true)
    end

    it 'saves thresholds and redirects back to scorecard' do
      patch organization_insights_og_scorecard_thresholds_path(organization), params: {
        thresholds: {
          'active_teammates' => {
            'yellow_threshold' => '5',
            'green_threshold' => '10',
            'threshold_mode' => 'absolute'
          }
        }
      }
      expect(response).to redirect_to(organization_insights_og_scorecard_path(organization))
      record = OgScorecardMetricThreshold.find_by(company: organization, metric_key: 'active_teammates')
      expect(record.yellow_threshold).to eq(5)
      expect(record.green_threshold).to eq(10)
    end
  end

  describe 'GET /organizations/:organization_id/insights/check_ins_progress' do
    before do
      allow_any_instance_of(OrganizationPolicy).to receive(:check_ins_health?).and_return(true)
    end

    it 'returns http success' do
      get organization_insights_check_ins_progress_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders Check-ins Progress insights page with timeframe links and charts' do
      get organization_insights_check_ins_progress_path(organization)
      expect(response.body).to include(I18n.t('terminology.insights_clarity_check_ins_progress'))
      expect(response.body).to include('Switch object')
      expect(response.body).to include('Switch page type')
      expect(response.body).to include('Last 90 days')
      expect(response.body).to include('Last Year')
      expect(response.body).to include('All-Time')
      expect(response.body).to include('Custom')
      expect(response.body).to include('check-ins-progress-chart')
      expect(response.body).to include('check-ins-by-department-chart')
      expect(response.body).to include('Check-ins by department')
      expect(response.body).to include('Department leaderboard')
      expect(response.body).to include('Aggregated Gruuv Health Required Clarity by department')
      expect(response.body).to include('% clear')
    end

    it 'renders department leaderboard section (sort links when rows present, else empty state)' do
      get organization_insights_check_ins_progress_path(organization)
      expect(response.body).to include('Department leaderboard')
      expect(response).to have_http_status(:success)
    end

    it 'returns success with sort=name' do
      get organization_insights_check_ins_progress_path(organization, sort: 'name')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Department leaderboard')
    end

    it 'returns success with sort=completion_rate' do
      get organization_insights_check_ins_progress_path(organization, sort: 'completion_rate')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Department leaderboard')
    end

    it 'shows department leaderboard section (table or empty state)' do
      get organization_insights_check_ins_progress_path(organization)
      expect(response.body).to include('Department leaderboard')
      expect(response.body).to include('Aggregated Gruuv Health Required Clarity by department')
      expect(response.body).to include('% clear')
      expect(response).to have_http_status(:success)
    end

    it 'returns success with timeframe=year' do
      get organization_insights_check_ins_progress_path(organization, timeframe: 'year')
      expect(response).to have_http_status(:success)
    end

    it 'returns success with timeframe=all_time' do
      get organization_insights_check_ins_progress_path(organization, timeframe: 'all_time')
      expect(response).to have_http_status(:success)
    end
  end

  describe 'GET /organizations/:organization_id/insights/feedback_requests' do
    before do
      allow_any_instance_of(OrganizationPolicy).to receive(:view_feedback_requests?).and_return(true)
    end

    it 'returns http success' do
      get organization_insights_feedback_requests_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders feedback requests insights page with timeframe links' do
      get organization_insights_feedback_requests_path(organization)
      expect(response.body).to include('Insights: Feedback Requests')
      expect(response.body).to include('Last 90 days')
      expect(response.body).to include('Last Year')
      expect(response.body).to include('All-Time')
      expect(response.body).to include('Custom')
    end

    it 'returns success with timeframe=year' do
      get organization_insights_feedback_requests_path(organization, timeframe: 'year')
      expect(response).to have_http_status(:success)
    end

    it 'returns success with timeframe=all_time' do
      get organization_insights_feedback_requests_path(organization, timeframe: 'all_time')
      expect(response).to have_http_status(:success)
    end

    it 'includes the feedback requests created chart container' do
      get organization_insights_feedback_requests_path(organization)
      expect(response.body).to include('feedback-requests-created-chart')
    end

    it 'includes the feedback observations published chart container' do
      get organization_insights_feedback_requests_path(organization)
      expect(response.body).to include('feedback-observations-published-chart')
    end

    it 'includes top 10 feedback givers, assignments, and abilities sections' do
      get organization_insights_feedback_requests_path(organization)
      expect(response.body).to include('Top 10 Feedback Givers')
      expect(response.body).to include('Top 10 Assignments Requested')
      expect(response.body).to include('Top 10 Abilities Requested')
    end
  end

  describe 'GET /organizations/:organization_id/insights/acknowledgements' do
    it 'returns http success' do
      get organization_insights_acknowledgements_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders timeframe controls and defaults to just me' do
      get organization_insights_acknowledgements_path(organization)
      expect(response.body).to include('Insights: Acknowledgements')
      expect(response.body).to include('Last 90 days')
      expect(response.body).to include('Last Year')
      expect(response.body).to include('All-Time')
      expect(response.body).to include('Who to show')
      expect(response.body).to include('<select name="teammate_filter"')
      expect(response.body).to include('>Me<')
      expect(response.body).to include('context-callout')
      expect(response.body).to include('bi-info-circle')
      expect(response.body).to include("can view other people's acknowledgements")
    end

    it 'lists the current teammate finalized check-ins and status buckets' do
      assignment = create(:assignment, company: organization, title: 'Insights Ack Assignment')
      create(:assignment_check_in, :officially_completed,
             teammate: teammate,
             assignment: assignment,
             official_check_in_completed_at: 2.days.ago,
             employee_acknowledged_at: 1.day.ago)

      get organization_insights_acknowledgements_path(organization)

      expect(response.body).to include('Insights Ack Assignment')
      expect(response.body).to include(
        "#{organization_teammate_assignment_path(organization, teammate, assignment)}#research-all-check-ins"
      )
      expect(response.body).to include('Acknowledged:')
      expect(response.body).to include('Unacknowledged:')
      expect(response.body).not_to include('Disagreed:')
    end

    it 'shows grouped who-to-show and status button group for employment managers' do
      teammate.update!(can_manage_employment: true)
      get organization_insights_acknowledgements_path(organization)
      expect(response.body).to include('Who to show')
      expect(response.body).to include('All employees')
      expect(response.body).to include('>Me<')
      expect(response.body).to include('By manager').or include('Teammates').or include('optgroup')
      expect(response.body).to include('<select name="teammate_filter"')
      expect(response.body).not_to include("can view other people's acknowledgements.")
      expect(response.body).to include('Status')
      expect(response.body).to include('>Acknowledged<')
      expect(response.body).to include('>Unacknowledged<')
      expect(response.body).to include('>Skipped Ack<')
      expect(response.body).to include('aria-label="Acknowledgement status"')
    end

    it 'shows teammate and manager columns and can filter the table to unacknowledged only' do
      manager_person = create(:person, first_name: 'Alex', last_name: 'Boss')
      manager_teammate = create(:company_teammate,
                                person: manager_person,
                                organization: organization,
                                first_employed_at: 1.year.ago,
                                last_terminated_at: nil)
      create(:employment_tenure,
             teammate: teammate,
             company: organization,
             manager_teammate: manager_teammate,
             started_at: 1.year.ago,
             ended_at: nil)
      assignment = create(:assignment, company: organization, title: 'Acked Item')
      create(:assignment_check_in, :officially_completed,
             teammate: teammate,
             assignment: assignment,
             official_check_in_completed_at: 2.days.ago,
             employee_acknowledged_at: 1.day.ago)
      pending_assignment = create(:assignment, company: organization, title: 'Pending Item')
      create(:assignment_check_in, :officially_completed,
             teammate: teammate,
             assignment: pending_assignment,
             official_check_in_completed_at: 3.days.ago)

      get organization_insights_acknowledgements_path(organization, status_filter: 'unacknowledged')

      expect(response).to have_http_status(:success)
      expect(response.body).to include('>Teammate<')
      expect(response.body).to include('>Manager<')
      expect(response.body).to include(teammate.person.display_name)
      expect(response.body).to include(manager_person.casual_name)
      expect(response.body).to include('Pending Item')
      expect(response.body).not_to include('Acked Item')
      expect(response.body).to include('showing 1 in table')
    end

    it 'ignores unauthorized teammate query params and does not show their acknowledgements' do
      hr_person = create(:person, first_name: 'Pat', last_name: 'Hr')
      create(:company_teammate,
             person: hr_person,
             organization: organization,
             can_manage_employment: true,
             first_employed_at: 1.year.ago,
             last_terminated_at: nil)
      other_person = create(:person, first_name: 'Sam', last_name: 'Other')
      other_teammate = create(:company_teammate,
                              person: other_person,
                              organization: organization,
                              first_employed_at: 1.year.ago,
                              last_terminated_at: nil)
      other_assignment = create(:assignment, company: organization, title: 'Secret Other Ack')
      create(:assignment_check_in, :officially_completed,
             teammate: other_teammate,
             assignment: other_assignment,
             official_check_in_completed_at: 2.days.ago,
             employee_acknowledged_at: 1.day.ago,
             employee_acknowledgement_notes: 'Private other notes')

      get organization_insights_acknowledgements_path(
        organization,
        teammate_filter: "teammate_#{other_teammate.id}",
        timeframe: 'all_time'
      )

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Only #{hr_person.casual_name} can view other people's acknowledgements.")
      expect(response.body).not_to include('Secret Other Ack')
      expect(response.body).not_to include('Private other notes')
      expect(response.body).to include('value="just_me">Me</option>')
    end

    it 'allows viewing your own teammate filter without employment management' do
      get organization_insights_acknowledgements_path(
        organization,
        teammate_filter: "teammate_#{teammate.id}"
      )

      expect(response).to have_http_status(:success)
      expect(response.body).not_to include("Only #{teammate.person.casual_name} can view other people's acknowledgements.")
      expect(response.body).not_to match(/alert-warning.*can view other people's acknowledgements/)
    end

    it 'shows the who and status filters in one row even without employment management' do
      get organization_insights_acknowledgements_path(organization)
      expect(response.body).to include('Who to show')
      expect(response.body).to include('Status')
      expect(response.body).to include('aria-label="Acknowledgement status"')
      expect(response.body).to include('>All<')
      expect(response.body).to include('>Acknowledged<')
      expect(response.body).to include('>Unacknowledged<')
      expect(response.body).to include('col-md-4')
      expect(response.body).to include('<select name="teammate_filter"')
      expect(response.body).to include("can view other people's acknowledgements")
    end
  end

  describe 'GET /organizations/:organization_id/insights/og_consultations' do
    it 'returns http success' do
      get organization_insights_og_consultations_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders OG Consultations insights with timeframe links and page help' do
      get organization_insights_og_consultations_path(organization)
      expect(response.body).to include('Insights: OG Consultations')
      expect(response.body).to include('Last 90 days')
      expect(response.body).to include('Last Year')
      expect(response.body).to include('All-Time')
      expect(response.body).to include('Custom')
      expect(response.body).to include('Goal of this page')
      expect(response.body).to include('What is MAAP?')
    end

    it 'returns success with timeframe=year' do
      get organization_insights_og_consultations_path(organization, timeframe: 'year')
      expect(response).to have_http_status(:success)
    end

    it 'returns success with timeframe=all_time' do
      get organization_insights_og_consultations_path(organization, timeframe: 'all_time')
      expect(response).to have_http_status(:success)
    end

    it 'includes chart containers and runner section' do
      get organization_insights_og_consultations_path(organization)
      expect(response.body).to include('og-consultations-by-kind-week-chart')
      expect(response.body).to include('og-consultations-kinds-pie-chart')
      expect(response.body).to include('Top 10 Consultation Runners')
      expect(response.body).to include('Health nudges')
      expect(response.body).to include('health-nudges-weekly-chart')
      expect(response.body).to include('Top 10 nudgers')
      expect(response.body).to include('Top 10 managers nudged')
      expect(response.body).to include('Sent body source')
    end

    it 'shows kind labels and runner names for consultations in range' do
      teammate = create(:company_teammate, :assigned_employee, organization: organization)
      ability = create(:ability, company: organization)
      create_ability_clarity_consultation!(
        ability: ability,
        status: 'completed',
        triggered_by_teammate: teammate,
        completed_at: Time.current
      )

      get organization_insights_og_consultations_path(organization, timeframe: 'year')

      expect(response.body).to include('Ability clarity')
      expect(response.body).to include(teammate.person.display_name)
      expect(response.body).to match(%r{<strong>\s*1\s*</strong>})
      expect(response.body).to include('consultations in this period')
      expect(response.body).to include('Completed: 1')
    end
  end

  describe 'GET /organizations/:organization_id/insights/prompts' do
    before do
      allow_any_instance_of(OrganizationPolicy).to receive(:view_prompts?).and_return(true)
    end

    it 'returns http success' do
      get organization_insights_prompts_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders prompts insights page with timeframe links' do
      get organization_insights_prompts_path(organization)
      expect(response.body).to include('Insights: Prompts')
      expect(response.body).to include('Last 90 days')
      expect(response.body).to include('Last Year')
      expect(response.body).to include('All-Time')
      expect(response.body).to include('Custom')
    end

    it 'returns success with timeframe=year' do
      get organization_insights_prompts_path(organization, timeframe: 'year')
      expect(response).to have_http_status(:success)
    end

    it 'returns success with timeframe=all_time' do
      get organization_insights_prompts_path(organization, timeframe: 'all_time')
      expect(response).to have_http_status(:success)
    end

    it 'includes the answers chart container' do
      get organization_insights_prompts_path(organization)
      expect(response.body).to include('prompts-answers-by-template-chart')
    end

    it 'includes the teammates chart container' do
      get organization_insights_prompts_path(organization)
      expect(response.body).to include('prompts-teammates-by-template-chart')
    end

    it 'includes download button with access scope and teammate count' do
      get organization_insights_prompts_path(organization)
      expect(response.body).to include('I have access to')
      expect(response.body).to include('teammates.')
      expect(response.body).to include('prompts/download')
    end
  end

  describe 'GET /organizations/:organization_id/insights/prompts/download' do
    before do
      allow_any_instance_of(OrganizationPolicy).to receive(:view_prompts?).and_return(true)
    end

    it 'returns CSV with correct headers' do
      get organization_insights_prompts_download_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Teammate')
      expect(response.body).to include('Prompt template name')
      expect(response.body).to include('Date created')
    end
  end

  describe 'GET /organizations/:organization_id/insights/goals' do
    before do
      allow_any_instance_of(OrganizationPolicy).to receive(:view_goals?).and_return(true)
    end

    it 'returns http success' do
      get organization_insights_goals_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders goals insights page with timeframe links and object/lens switchers' do
      allow_any_instance_of(OrganizationPolicy).to receive(:goals_health?).and_return(true)
      get organization_insights_goals_path(organization)
      expect(response.body).to include('Insights: Goals')
      expect(response.body).to include('Switch object')
      expect(response.body).to include('Switch page type')
      expect(response.body).to include(organization_goals_path(organization))
      expect(response.body).to include(organization_goals_health_path(organization))
      expect(response.body).to include('Last 90 days')
      expect(response.body).to include('Last Year')
      expect(response.body).to include('All-Time')
      expect(response.body).to include('Custom')
      expect(response.body).to include('Goals created')
      expect(response.body).to include('Goals with a confidence check')
      expect(response.body).to include('Stale goals')
      expect(response.body).to include('Goals completed')
      expect(response.body).to include('Completed and hit')
      expect(response.body).to match(/During the timespan between .+ and .+…/)
    end

    it 'returns success with timeframe=custom and from/to dates' do
      get organization_insights_goals_path(
        organization,
        timeframe: 'custom',
        from: 30.days.ago.to_date.iso8601,
        to: Time.zone.today.iso8601
      )
      expect(response).to have_http_status(:success)
      expect(response.body).to include('goals-by-week-chart')
    end

    it 'returns success with timeframe=year' do
      get organization_insights_goals_path(organization, timeframe: 'year')
      expect(response).to have_http_status(:success)
    end

    it 'returns success with timeframe=all_time' do
      get organization_insights_goals_path(organization, timeframe: 'all_time')
      expect(response).to have_http_status(:success)
    end

    it 'includes the goals by week chart container' do
      get organization_insights_goals_path(organization)
      expect(response.body).to include('goals-by-week-chart')
    end

    it 'includes the goals employees chart container' do
      get organization_insights_goals_path(organization)
      expect(response.body).to include('goals-employees-chart')
    end

    it 'includes lifecycle and association chart containers' do
      get organization_insights_goals_path(organization)
      expect(response.body).to include('goals-lifecycle-chart')
      expect(response.body).to include('goals-association-chart')
    end

    it 'includes the goals network graph section with organization and network chart tabs' do
      create(:goal, creator: teammate, owner: teammate, company: organization, privacy_level: 'everyone_in_company', started_at: 1.week.ago)
      get organization_insights_goals_path(organization)
      expect(response.body).to include('Goals Network')
      expect(response.body).to include('goals-network-graph')
      expect(response.body).to include('Organization')
      expect(response.body).to include('data-goals-network-graph-target="organizationContainer"')
      expect(response.body).to include('assignment-accountability-flow')
      expect(response.body).to match(/aria-selected="true"[^>]*class="[^"]*nav-link active[^"]*"[^>]*>\s*Network/m)
      expect(response.body).not_to include('goals-network-mermaid')
      expect(response.body).not_to include('mermaid.min.js')
    end

    it 'includes an hr divider between the network graph and timeframe-dependent content' do
      get organization_insights_goals_path(organization)
      body = response.body
      network_idx = body.index('Goals Network')
      timeframe_idx = body.index('Last 90 days')
      expect(network_idx).to be_present
      expect(timeframe_idx).to be_present
      expect(body).to include('my-5')
    end

    it 'shows goals network flowchart when company-visible goals exist' do
      goal = create(:goal, creator: teammate, owner: teammate, company: organization, privacy_level: 'everyone_in_company', started_at: 1.week.ago)
      get organization_insights_goals_path(organization)
      expect(response.body).to include(goal.title)
    end

    it 'shows goal links in the network graph' do
      parent = create(:goal, creator: teammate, owner: teammate, company: organization, privacy_level: 'everyone_in_company', started_at: 1.week.ago)
      child = create(:goal, creator: teammate, owner: teammate, company: organization, privacy_level: 'everyone_in_company', started_at: 1.week.ago)
      create(:goal_link, parent: parent, child: child)
      get organization_insights_goals_path(organization)
      expect(response.body).to include(parent.title)
      expect(response.body).to include(child.title)
    end
  end

  describe 'GET /organizations/:organization_id/insights/abilities' do
    before do
      allow_any_instance_of(OrganizationPolicy).to receive(:view_abilities?).and_return(true)
    end

    it 'returns http success' do
      get organization_insights_abilities_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders abilities insights page with chart containers and timeframe links' do
      allow_any_instance_of(OrganizationPolicy).to receive(:abilities_health?).and_return(true)
      get organization_insights_abilities_path(organization)
      expect(response.body).to include('Insights: Abilities')
      expect(response.body).to include('Switch object')
      expect(response.body).to include('Switch page type')
      expect(response.body).to include('page-context-nav')
      expect(response.body).to include(organization_abilities_path(organization))
      expect(response.body).to include(organization_abilities_health_path(organization))
      expect(response.body).to include('Distribution of defined Milestones per Ability')
      expect(response.body).to include('Abilities by number of Assignments (grouped by Required Milestone)')
      expect(response.body).to include('Below are time-based analytics')
      expect(response.body).to include('Last 90 days')
      expect(response.body).to include('Custom')
      expect(response.body).to include('milestones-distribution-chart')
      expect(response.body).to include('assignments-per-ability-chart')
      expect(response.body).to include('abilities-updated-chart')
      expect(response.body).to include('observation-ratings-chart')
      expect(response.body).not_to include('milestones-earned-chart')
      expect(response.body).not_to include('Milestones earned (by week)')
    end

    it 'returns success with timeframe=year' do
      get organization_insights_abilities_path(organization, timeframe: 'year')
      expect(response).to have_http_status(:success)
    end
  end

  describe 'GET /organizations/:organization_id/insights/milestones' do
    before do
      allow_any_instance_of(OrganizationPolicy).to receive(:view_abilities?).and_return(true)
    end

    it 'returns http success' do
      get organization_insights_milestones_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders milestones earned chart and object lens switchers' do
      allow_any_instance_of(OrganizationPolicy).to receive(:milestones_health?).and_return(true)
      allow_any_instance_of(OrganizationPolicy).to receive(:show?).and_return(true)
      get organization_insights_milestones_path(organization)
      expect(response.body).to include('Insights: Milestones')
      expect(response.body).to include('Switch object')
      expect(response.body).to include('Switch page type')
      expect(response.body).to include(celebrate_milestones_organization_path(organization))
      expect(response.body).to include(organization_milestones_health_path(organization))
      expect(response.body).to include('milestones-earned-chart')
      expect(response.body).to include('Milestones earned (by week)')
    end
  end
end
