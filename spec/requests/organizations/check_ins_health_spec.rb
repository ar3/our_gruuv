# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Check-ins Health', type: :request do
  let(:company) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) do
    create(:teammate, person: person, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil, can_manage_employment: true)
  end

  before do
    teammate
    sign_in_as_teammate_for_request(person, company)
  end

  describe 'GET /organizations/:organization_id/check_ins_health' do
    it 'returns success and shows filter and table' do
      get organization_check_ins_health_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Check-ins Health')
      expect(response.body).to include('Goal of this page')
      expect(response.body).to include('checkInsHealthPageHelp')
      expect(response.body).to include('Top bar (Gruuv Health Required Clarity)')
      expect(response.body).to include('Bottom bar (action-based)')
      expect(response.body).to include('Gruuv Health Required Clarity')
      expect(response.body).to include('Who to show')
      expect(response.body).to include('Aspirations')
      expect(response.body).to include('Assignments')
      expect(response.body).to include('Position')
      expect(response.body).not_to include('>Milestones<')
    end

    it "shows health dashboard switcher with links to goals and observations health" do
      get organization_check_ins_health_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization_goals_health_path(company, manager_id: "everyone"))
      expect(response.body).to include(organization_observations_health_path(company, manager_id: "everyone"))
      expect(response.body).to include('aria-label="Health dashboards"')
    end

    it "shows a collapsed Check-ins Health nudge panel for a concrete manager filter" do
      report_teammate = create(:teammate, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil)
      create(:employment_tenure, teammate: report_teammate, company: company, manager_teammate: teammate, started_at: 1.month.ago)

      get organization_check_ins_health_path(company), params: { manager_id: "CompanyTeammate_#{teammate.id}" }
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Check-ins Health, nudge for")
      expect(response.body).to include("healthNudge-check_ins_health")
      expect(response.body).to include("Consult OG")
      expect(response.body).to include("We'll automatically add a link/button to this")
    end

    it "includes Clarity waiting counts in the Check-ins Health suggested nudge" do
      report_person = create(:person, first_name: "Alex", last_name: "River")
      report_teammate = create(
        :teammate,
        person: report_person,
        organization: company,
        first_employed_at: 1.month.ago,
        last_terminated_at: nil
      )
      create(:employment_tenure, teammate: report_teammate, company: company, manager_teammate: teammate, started_at: 1.month.ago)
      EngagementHealthStatus.create!(
        teammate: report_teammate,
        organization: company,
        level: "category",
        category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
        status: EngagementHealth::NEEDS_ATTENTION,
        inputs: { "item_count" => 1 },
        computed_at: Time.current
      )
      EngagementHealthStatus.create!(
        teammate: report_teammate,
        organization: company,
        level: "item",
        category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
        entity_type: "Assignment",
        entity_id: 77,
        status: EngagementHealth::NEEDS_ATTENTION,
        inputs: {
          "name" => "Support Desk",
          "open_employee_completed" => true,
          "open_manager_completed" => false
        },
        computed_at: Time.current
      )

      get organization_check_ins_health_path(company), params: { manager_id: "CompanyTeammate_#{teammate.id}" }
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Check-ins Health, nudge for")
      expect(response.body).to include("healthNudge-check_ins_health")
      expect(response.body).to include("Consult OG")
      expect(response.body).to include("1 waiting on you")
    end

    it "renders the Consult OG status banner with a single-query status URL while in flight" do
      report_teammate = create(:teammate, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil)
      create(:employment_tenure, teammate: report_teammate, company: company, manager_teammate: teammate, started_at: 1.month.ago)
      OgConsultation.create!(
        kind: OgConsultation::KIND_CHECK_INS_HEALTH_NUDGE,
        subject: teammate,
        organization: company,
        triggered_by_teammate: teammate,
        status: "processing",
        billable: true,
        prompt_version: HealthNudges::NudgePrompts::PROMPT_VERSION,
        units_total: 1,
        units_completed: 0,
        started_at: Time.current
      )

      get organization_check_ins_health_path(company), params: { manager_id: "CompanyTeammate_#{teammate.id}", nudge: 1 }

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Check-ins Health Consult OG is processing")
      expect(response.body).to include("og-consultation-status-poll")
      expect(response.body).to include("manager_id=CompanyTeammate_#{teammate.id}")
      expect(response.body).to include("health_object=check_ins_health")
      expect(response.body).not_to match(/health_nudge_consult\/status\?[^"']*\?/)
    end

    it 'shows By manager link when user can view by manager' do
      get organization_check_ins_health_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('By manager')
      expect(response.body).to include(organization_check_ins_health_by_manager_path(company))
    end

    it 'shows employee summary CSV download button' do
      get organization_check_ins_health_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Download employee check-in summary CSV')
      expect(response.body).to include(organization_check_ins_health_employee_summary_export_path(company))
    end

    it 'with manager_id=just_me returns success' do
      get organization_check_ins_health_path(company), params: { manager_id: 'just_me' }
      expect(response).to have_http_status(:success)
    end

    it 'shows secondary Gruuv Health alert, computed-ago, and toolbar Refresh all when engagement health exists' do
      EngagementHealthStatus.create!(
        teammate: teammate,
        organization: company,
        level: 'item',
        category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
        entity_type: 'Assignment',
        entity_id: 456,
        status: EngagementHealth::NEEDS_ATTENTION,
        inputs: {
          'name' => 'Task',
          'action_bar_color' => 'red',
          'open_check_in_present' => false,
          'days_since_last_event' => 95,
          'never' => false
        },
        computed_at: Time.current
      )
      EngagementHealthStatus.create!(
        teammate: teammate,
        organization: company,
        level: 'category',
        category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
        status: EngagementHealth::NEEDS_ATTENTION,
        inputs: { 'item_count' => 1 },
        computed_at: Time.current
      )

      get organization_check_ins_health_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Consider checking in on: Task (Last check-in was 95 days ago)')
      expect(response.body).not_to include('(Needs Attention)')
      expect(response.body).to include('Computed')
      expect(response.body).to include('ago')
      expect(response.body).to match(/Refresh all \(\d+\)/)
      expect(response.body).to include('% clear')
      expect(response.body).to include('clarity-action-slots-summary')
      expect(response.body).to include(up_next_organization_company_teammate_check_ins_path(company, teammate))
    end
  end

  describe 'GET /organizations/:organization_id/check_ins_health_export' do
    it 'returns CSV attachment' do
      get organization_check_ins_health_export_path(company)
      expect(response).to have_http_status(:success)
      expect(response.content_type).to include('text/csv')
      expect(response.headers['Content-Disposition']).to include('attachment')
    end
  end

  describe 'GET /organizations/:organization_id/check_ins_health_employee_summary_export' do
    it 'returns CSV attachment' do
      get organization_check_ins_health_employee_summary_export_path(company)
      expect(response).to have_http_status(:success)
      expect(response.content_type).to include('text/csv')
      expect(response.headers['Content-Disposition']).to include('attachment')
    end
  end

  describe 'GET /organizations/:organization_id/check_ins_health_by_manager' do
    context 'when user has manage_employment' do
      it 'returns success and shows by manager content' do
        get organization_check_ins_health_by_manager_path(company)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Check-ins Health by Manager')
        expect(response.body).to include('Manager')
        # With manager rows: table with Aspirations header and sort toggle; without: empty state
        has_table = response.body.include?('Aspirations')
        has_empty_state = response.body.include?('No managers with direct reports')
        expect(has_table || has_empty_state).to be true
        expect(response.body).to include('% clear') if has_table
      end
    end

    context 'when user is not a manager and does not have manage_employment' do
      before do
        teammate.update!(can_manage_employment: false)
        teammate.reload
        # Re-stub so current_company_teammate returns the updated teammate
        allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(teammate)
      end

      it 'redirects to check_ins_health with alert' do
        get organization_check_ins_health_by_manager_path(company)
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(organization_check_ins_health_path(company))
      end
    end
  end

  describe 'POST /organizations/:organization_id/check_ins_health_refresh_all' do
    include ActiveJob::TestHelper

    it 'enqueues Gruuv Health refresh jobs for the current filtered teammates' do
      expect do
        post organization_check_ins_health_refresh_all_path(company), params: { manager_id: 'just_me' }
      end.to have_enqueued_job(EngagementHealthRefreshJob).with(teammate.id)

      job_classes = enqueued_jobs.map { |job| job[:job] }
      expect(job_classes).to include(EngagementHealthRefreshJob)

      expect(response).to have_http_status(:redirect)
      expect(response).to redirect_to(organization_check_ins_health_path(company, manager_id: 'just_me'))
    end
  end
end
