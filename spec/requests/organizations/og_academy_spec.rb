# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Organizations::OgAcademy', type: :request do
  let(:company) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: company) }

  before do
    teammate
    sign_in_as_teammate_for_request(person, company)
  end

  describe 'GET /organizations/:organization_id/og_academy' do
    it 'returns success and renders the shell with lazy frames' do
      get organization_og_academy_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('OG Academy')
      expect(response.body).to include('Quick Start')
      expect(response.body).to include('OG Mastery milestones')
      expect(response.body).to include('Custom dashboard')
      expect(response.body).to include('Choose your home base')
      expect(response.body).to include('Learn OurGruuv by doing... quick start now...')
      expect(response.body).to include('Welcome to OG Academy')
      expect(response.body).to include('continuous clarity and unfading growth')
      expect(response.body).to include('Goal of this page')
      expect(response.body).to include('Award a real milestone')
      expect(response.body).to include('My Growth · Experiences')
      expect(response.body).to include('Celebrate Milestones')
      expect(response.body).to include('Award Milestone')
      expect(response.body).to include('context-callout')
      expect(response.body).not_to include('coming soon')
      expect(response.body).to include(organization_og_academy_quick_start_path(company))
      expect(response.body).to include(organization_og_academy_milestones_path(company))
      expect(response.body).to include('Loading Quick Start')
      expect(response.body).to include('Loading OG Mastery milestones')
      expect(response.body).to include('og-academy-lazy-frame-placeholder')
      expect(response.body).to include('min-height: 300px')
      expect(response.body).to include('target="_top"')
      expect(response.body).not_to include('turbo-cache-control')
    end

    it 'embeds Start Here widgets below milestones with scroll-gated loading' do
      get organization_og_academy_path(company)
      body = response.body
      expect(body).to include('Custom dashboard')
      expect(body).to include('start-here-dashboard-skeleton')
      expect(body).to include('Manage what widgets appear')
      expect(body).to include('data-start-here-dashboard-load-on-scroll-value="true"')
      expect(body).to include('return_to')
      expect(body).to include('og_academy')
      expect(body).to include('December 1, 2026')
      expect(body).not_to include('Other ways to customize OurGruuv')
      expect(body.index('og-academy-widgets')).to be > body.index('og-academy-milestones')
      expect(body.index('og-academy-widgets')).to be < body.index('og-academy-home')
    end

    it 'renders the Explore button row between Quick Start and OG Mastery' do
      get organization_og_academy_path(company)
      expect(response).to have_http_status(:success)
      body = response.body
      expect(body).to include('Explore:')
      expect(body).to include(celebrate_milestones_organization_path(company))
      expect(body).to include(organization_abilities_path(company))
      expect(body).to include(organization_assignments_path(company))
      expect(body).to include(organization_positions_path(company))
      expect(body).to include('>M</span>')
      expect(body).to include('>ilestones</span>')
      expect(body).to include('>A</span>')
      expect(body).to include('>bilities</span>')
      expect(body).to include('>ssignments</span>')
      expect(body).to include('>P</span>')
      expect(body).to include('>ositions</span>')
      expect(body.index('Explore:')).to be > body.index('og_academy_quick_start')
      expect(body.index('Explore:')).to be < body.index('og-academy-milestones')
      health_label = "you and your team&#39;s OG Health"
      library_label = "#{company.name} Library"
      teams_label = "#{company.name} teams"
      scorecard_label = "#{company.name} OG Scorecard"
      leaderboard_label = "#{company.name} OG Leaderboard"
      expect(body).to include('… or explore')
      expect(body).to include(health_label)
      expect(body).to include(library_label)
      expect(body).to include(teams_label)
      expect(body).to include(scorecard_label)
      expect(body).to include(leaderboard_label)
      expect(body).to include(organization_og_health_path(company))
      expect(body).to include(organization_clarity_documents_path(company))
      expect(body).to include(organization_teams_path(company))
      expect(body).to include(organization_insights_og_scorecard_path(company))
      expect(body).to include(organization_insights_real_og_leaders_path(company))
      expect(body.index(health_label)).to be > body.index('Explore:')
      expect(body.index(health_label)).to be < body.index(library_label)
      expect(body.index(library_label)).to be < body.index(teams_label)
      expect(body.index(teams_label)).to be < body.index(scorecard_label)
      expect(body.index(scorecard_label)).to be < body.index(leaderboard_label)
      expect(body.index(health_label)).to be < body.index('og-academy-milestones')
    end
  end

  describe 'GET /organizations/:organization_id/og_academy/quick_start' do
    it 'includes the viewer and action links' do
      get organization_og_academy_quick_start_path(company), headers: { 'Turbo-Frame' => 'og_academy_quick_start' }
      expect(response).to have_http_status(:success)
      expect(response.body).to include(person.casual_name)
      one_thing_path = organization_company_teammate_one_on_one_link_path(company, teammate)
      expect(response.body).to include("href=\"#{one_thing_path}\"")
      expect(response.body).to include('rounded-circle')
      expect(response.body).to include('Check-in')
      expect(response.body).to include('Observe')
      expect(response.body).to include('Goals')
      expect(response.body).to include('OGO')
      expect(response.body).to include('<strong>0</strong> active.')
      expect(response.body).to include('<strong>0</strong> completed in 90 days.')
      expect(response.body).to include(up_next_organization_company_teammate_check_ins_path(company, teammate))
      expect(response.body).to include(my_growth_goals_organization_company_teammate_path(company, teammate))
      expect(response.body).to include(ogos_organization_company_teammate_path(company, teammate))
      ogo_path = ogos_organization_company_teammate_path(company, teammate)
      growth_path = my_growth_goals_organization_company_teammate_path(company, teammate)
      up_next_path = up_next_organization_company_teammate_check_ins_path(company, teammate)
      expect(response.body.index(ogo_path)).to be < response.body.index(growth_path)
      expect(response.body.index(growth_path)).to be < response.body.index(up_next_path)
      expect(response.body).to include('target="_top"')
    end

    it 'shows next-due / overdue check-in caption under percent clear' do
      last_finalized = 100.days.ago.to_date
      due_on = last_finalized + EngagementHealth::Thresholds::REQUIRED_CLARITY_NEEDS_ATTENTION_AT_DAYS
      EngagementHealthStatus.create!(
        teammate: teammate,
        organization: company,
        level: 'item',
        category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
        entity_type: 'Assignment',
        entity_id: 42,
        status: EngagementHealth::NEEDS_ATTENTION,
        inputs: {
          'name' => 'Frontend Craft',
          'last_event_at' => last_finalized.iso8601,
          'never' => false,
          'days_since_last_event' => 100
        },
        computed_at: Time.current
      )

      get organization_og_academy_quick_start_path(company), headers: { 'Turbo-Frame' => 'og_academy_quick_start' }
      expect(response).to have_http_status(:success)
      body = response.body
      expect(body).to include('% clear')
      expect(body).to include("Overdue as of #{due_on.strftime('%Y-%m-%d')}")
      expect(body).to include('bi-circle-fill')
      expect(body).to include('text-danger')
      expect(body).to include('title="Assignment · Frontend Craft"')
    end

    it 'replaces percent clear with an asymmetric stall caption and keeps due/overdue' do
      assignment = create(:assignment, company: company, title: 'Frontend Craft')
      check_in = create(
        :assignment_check_in,
        :employee_completed,
        teammate: teammate,
        assignment: assignment,
        employee_completed_at: 6.days.ago
      )
      last_finalized = 100.days.ago.to_date
      due_on = last_finalized + EngagementHealth::Thresholds::REQUIRED_CLARITY_NEEDS_ATTENTION_AT_DAYS
      EngagementHealthStatus.create!(
        teammate: teammate,
        organization: company,
        level: 'item',
        category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
        entity_type: 'Assignment',
        entity_id: assignment.id,
        status: EngagementHealth::NEEDS_ATTENTION,
        inputs: {
          'name' => 'Frontend Craft',
          'last_event_at' => last_finalized.iso8601,
          'never' => false,
          'days_since_last_event' => 100,
          'open_check_in_present' => true,
          'open_check_in_id' => check_in.id,
          'open_employee_completed' => true,
          'open_manager_completed' => false,
          'open_ready_for_finalization' => false
        },
        computed_at: Time.current
      )

      get organization_og_academy_quick_start_path(company), headers: { 'Turbo-Frame' => 'og_academy_quick_start' }
      expect(response).to have_http_status(:success)
      body = response.body
      expect(body).to include('Waiting on')
      expect(body).to include('— 6d')
      expect(body).to include('text-warning')
      expect(body).not_to include('% clear')
      expect(body).to include("Overdue as of #{due_on.strftime('%Y-%m-%d')}")
    end

    it 'replaces percent clear with a stale review caption when joint review is waiting' do
      assignment = create(:assignment, company: company, title: 'Frontend Craft')
      check_in = create(
        :assignment_check_in,
        :ready_for_finalization,
        teammate: teammate,
        assignment: assignment,
        employee_completed_at: 5.days.ago,
        manager_completed_at: 4.days.ago
      )
      EngagementHealthStatus.create!(
        teammate: teammate,
        organization: company,
        level: 'item',
        category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
        entity_type: 'Assignment',
        entity_id: assignment.id,
        status: EngagementHealth::WARNING,
        inputs: {
          'name' => 'Frontend Craft',
          'open_check_in_present' => true,
          'open_check_in_id' => check_in.id,
          'open_employee_completed' => true,
          'open_manager_completed' => true,
          'open_ready_for_finalization' => true
        },
        computed_at: Time.current
      )

      get organization_og_academy_quick_start_path(company), headers: { 'Turbo-Frame' => 'og_academy_quick_start' }
      expect(response).to have_http_status(:success)
      body = response.body
      expect(body).to include('Review waiting — 4d')
      expect(body).to include('text-warning')
      expect(body).not_to include('% clear')
    end


    it 'shows Next due with a grey dot while the earliest item is in Grey Grace' do
      grace_until = 14.days.from_now.to_date
      EngagementHealthStatus.create!(
        teammate: teammate,
        organization: company,
        level: 'item',
        category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
        entity_type: 'Assignment',
        entity_id: 43,
        status: EngagementHealth::WARNING,
        inputs: {
          'name' => 'On Leave Assignment',
          'last_event_at' => 100.days.ago.iso8601,
          'never' => false,
          'needs_attention_at' => 10.days.ago.to_date.iso8601,
          'grace_until_at' => grace_until.iso8601,
          'clarity_check_in_grace' => true,
          'new_assignment_grace' => true
        },
        computed_at: Time.current
      )

      get organization_og_academy_quick_start_path(company), headers: { 'Turbo-Frame' => 'og_academy_quick_start' }
      expect(response).to have_http_status(:success)
      body = response.body
      expect(body).to include("Next due on #{(grace_until + 1.day).strftime('%Y-%m-%d')}")
      expect(body).to include('bi-circle-fill')
      expect(body).to include('text-secondary')
      expect(body).not_to include('Overdue as of')
    end


    it 'replaces My One Clarity Action with an expandable teammate views list' do
      get organization_og_academy_quick_start_path(company), headers: { 'Turbo-Frame' => 'og_academy_quick_start' }
      expect(response).to have_http_status(:success)
      body = response.body
      expect(body).to include('Show all of my views: Grow by Abilities, profile, and more')
      expect(body).to include("Views for #{person.casual_name}")
      expect(body).to include('ogAcademyTeammateLinks')
      expect(body).to include('data-bs-toggle="collapse"')
      expect(body).to include('internal-teammate-views-nav')
      expect(body).to include('1:1, about &amp; growth')
      expect(body).to include('Grow by')
      expect(body).to include('Grow by Abilities')
      expect(body.index('1:1, about &amp; growth')).to be < body.index('>Grow by<')
      expect(body.index('>Grow by<')).to be < body.index('Clarity check-ins')
      expect(body).to include(organization_company_teammate_one_on_one_link_path(company, teammate))
      expect(body).not_to include('internal-teammate-views-nav__expand-prompt')
      expect(body).not_to include('show all of my links...')
    end

    it "labels a direct report expand control with their casual name" do
      report_person = create(:person, first_name: 'Jamie', last_name: 'Report')
      report = create(:teammate, person: report_person, organization: company)
      create(:employment_tenure, teammate: report, company: company, manager_teammate: teammate)

      get organization_og_academy_quick_start_path(company), headers: { 'Turbo-Frame' => 'og_academy_quick_start' }
      expect(response).to have_http_status(:success)
      body = CGI.unescapeHTML(response.body)
      expect(body).to include("Show all of #{report_person.casual_name}'s views: Grow by Abilities, profile, and more")
      expect(body).to include("Views for #{report_person.casual_name}")
    end

    it 'keeps the query count flat as teammates take on more assignments' do
      report = create(:teammate, person: create(:person), organization: company)
      create(:employment_tenure, teammate: report, company: company, manager_teammate: teammate)
      add_assignments = lambda do |count|
        [teammate, report].each do |tm|
          count.times do
            assignment = create(:assignment, company: company)
            create(:assignment_tenure, teammate: tm, assignment: assignment, started_at: 3.months.ago, ended_at: nil)
            create(:assignment_check_in, teammate: tm, assignment: assignment, official_check_in_completed_at: nil)
            create(:assignment_check_in, :finalized, teammate: tm, assignment: assignment, official_check_in_completed_at: 20.days.ago)
          end
        end
      end
      add_assignments.call(1)

      expect_flat_query_count(grow: -> { add_assignments.call(2) }) do
        get organization_og_academy_quick_start_path(company), headers: { 'Turbo-Frame' => 'og_academy_quick_start' }
      end
    end
  end

  describe 'GET /organizations/:organization_id/og_academy/milestones' do
    it 'links incomplete criteria that have a destination and tooltips the rest' do
      get organization_og_academy_milestones_path(company), headers: { 'Turbo-Frame' => 'og_academy_milestones' }
      body = response.body
      expect(body).to include(select_type_organization_observations_path(company))
      expect(body).to include(select_create_organization_goals_path(company, for_company_teammate_id: teammate.id))
      expect(body).to include(organization_company_teammate_notifications_path(company, teammate))
      expect(body).to include(new_organization_feedback_request_path(company))
      expect(body).to include(ogos_feedback_requests_organization_company_teammate_path(company, "me"))
      expect(body).to include('bi-question-circle')
      expect(body).to include('Have a manager certify a milestone on a company Ability.')
      expect(body).to include('data-bs-toggle="tooltip"')
    end

    it 'shows all five milestone accordion titles without an admin fold' do
      get organization_og_academy_milestones_path(company), headers: { 'Turbo-Frame' => 'og_academy_milestones' }
      expect(response.body).to include('OG Mastery @ Milestone 1')
      expect(response.body).to include('OG Mastery @ Milestone 2')
      expect(response.body).to include('OG Mastery @ Milestone 3')
      expect(response.body).to include('OG Mastery @ Milestone 4')
      expect(response.body).to include('OG Mastery @ Milestone 5')
      expect(response.body).not_to include('Admin & cross-company levels')
    end

    it 'renders practice certificate chrome for milestones' do
      get organization_og_academy_milestones_path(company), headers: { 'Turbo-Frame' => 'og_academy_milestones' }
      expect(response.body).to include('og-academy-certificate')
      expect(response.body).to include('Practice certification in progress')
      expect(response.body).to include('requirements sealed')
      expect(response.body).not_to include('Certified so far')
      expect(response.body).to include('data-bs-toggle="popover"')
      expect(response.body).to include('Why it matters:')
      expect(response.body).to include('am observing')
      expect(response.body).to include('to see them demonstrate OG Mastery so that I can...')
      expect(response.body).to include('border-warning')
      expect(response.body).not_to include('AM OBSERVING')
      expect(response.body).to include('Practice track')
      expect(response.body).to include('target="_top"')
    end

    it 'starts a real award from the practice-to-real caption' do
      get organization_og_academy_milestones_path(company), headers: { 'Turbo-Frame' => 'og_academy_milestones' }
      expect(response).to have_http_status(:success)
      body = response.body
      expect(body).to include('Practice track')
      expect(body).to include('Award a real milestone')
      expect(body).to include(new_organization_teammate_milestone_path(company))
      expect(body).to include('btn-primary')
      expect(body.index('Practice track')).to be < body.index('Award a real milestone')
    end
  end

  describe 'POST /organizations/:organization_id/og_academy/update_start_page' do
    it 'updates the start page preference and redirects to the chosen path' do
      post organization_og_academy_update_start_page_path(company), params: { start_page: 'start_here' }
      expect(response).to redirect_to(organization_start_here_path(company))
      expect(UserPreference.for_person(person).preference("start_page_#{company.id}")).to eq('start_here')
    end
  end
end
