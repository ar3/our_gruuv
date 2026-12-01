# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Goals Health", type: :request do
  let(:company) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) do
    create(:teammate, person: person, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil, can_manage_employment: true)
  end

  before do
    teammate
    sign_in_as_teammate_for_request(person, company)
  end

  describe "GET /organizations/:organization_id/goals_health" do
    it "returns success and shows key sections" do
      get organization_goals_health_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Goals Health")
      expect(response.body).to include("goalsHealthPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Who to show")
      expect(response.body).to include("Goal Confidence")
      expect(response.body).to include("goals-health-spotlight-full")
      expect(response.body).to include("Warning")
      expect(response.body).to include("Needs Attention")
      expect(response.body).to include("Gruuv Health")
      expect(response.body).to include("Active:")
      expect(response.body).to include("Completed:")
      expect(response.body).to include("No active goals are attached")
      expect(response.body).to include("Drafts:")
      expect(response.body).to include("Other actions")
      expect(response.body).to match(/Refresh all \(\d+\)/)
      expect(response.body).to include("health-dashboard-toolbar")
      expect(response.body).not_to include("Top-level & associated")
      expect(response.body).not_to include("data-bs-toggle=\"popover\"")
    end

    it "shows object/lens header switchers and health dashboard switcher for Goals Health" do
      get organization_goals_health_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Switch object")
      expect(response.body).to include("Switch page type")
      expect(response.body).to include(organization_goals_path(company))
      expect(response.body).to include(organization_insights_goals_path(company))
      expect(response.body).to include(organization_sitemap_path(company))
      expect(response.body).to include('aria-label="Health dashboards"')
      expect(response.body).to include(organization_check_ins_health_path(company, manager_id: "everyone"))
      expect(response.body).to include(organization_observations_health_path(company, manager_id: "everyone"))
    end

    it "hides the Goals Health nudge panel unless a concrete manager is selected" do
      get organization_goals_health_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).not_to include("Goals Health, nudge for")
      expect(response.body).not_to include("healthNudge-goals_health")
    end

    it "shows a collapsed Goals Health nudge panel for a concrete manager filter" do
      report_person = create(:person, first_name: "Report", last_name: "Employee")
      report_teammate = create(:teammate, person: report_person, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil)
      create(:employment_tenure, teammate: teammate, company: company, started_at: 2.months.ago)
      create(:employment_tenure, teammate: report_teammate, company: company, manager_teammate: teammate, started_at: 1.month.ago)

      get organization_goals_health_path(company), params: { manager_id: "CompanyTeammate_#{teammate.id}" }
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Goals Health, nudge for")
      expect(response.body).to include("healthNudge-goals_health")
      expect(response.body).to include("health-dashboard-toolbar__nudge")
      expect(response.body).to include("health-dashboard-toolbar__secondary")
      expect(response.body).to include("health-dashboard-toolbar__leading")
      expect(response.body).to include("col-md-7")
      expect(response.body).to include("col-md-5")
      expect(response.body).to include("Consult OG")
      expect(response.body).to include("We'll automatically add a link/button to this")
      expect(response.body).to include("Send to me and")
      expect(response.body).to include("Send to me,")
      expect(response.body).to include('name="recipient_scope"')
      expect(response.body).to include("btn-outline-secondary")
      expect(response.body).to include('aria-expanded="false"')
      expect(response.body).to include("collapse")
      expect(response.body).to include("health-dashboard-nudge-panel")
      expect(response.body.index("Send to me and")).to be < response.body.index(">History<")
    end

    it "renders the Consult OG status banner with a single-query status URL while in flight" do
      report_person = create(:person, first_name: "Report", last_name: "Employee")
      report_teammate = create(:teammate, person: report_person, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil)
      create(:employment_tenure, teammate: teammate, company: company, started_at: 2.months.ago)
      create(:employment_tenure, teammate: report_teammate, company: company, manager_teammate: teammate, started_at: 1.month.ago)
      OgConsultation.create!(
        kind: OgConsultation::KIND_GOALS_HEALTH_NUDGE,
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

      get organization_goals_health_path(company), params: { manager_id: "CompanyTeammate_#{teammate.id}", nudge: 1 }

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Goals Health Consult OG is processing")
      expect(response.body).to include("og-consultation-status-poll")
      expect(response.body).to include("manager_id=CompanyTeammate_#{teammate.id}")
      expect(response.body).to include("health_object=goals_health")
      expect(response.body).not_to match(/health_nudge_consult\/status\?[^"']*\?/)
    end

    it "uses aggregate counts that ignore privacy for table/spotlight data" do
      report_person = create(:person, first_name: "Report", last_name: "Employee")
      report_teammate = create(:teammate, person: report_person, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil)
      create(:employment_tenure, teammate: teammate, company: company, started_at: 2.months.ago)
      create(:employment_tenure, teammate: report_teammate, company: company, manager_teammate: teammate, started_at: 1.month.ago)

      goal = create(
        :goal,
        owner: report_teammate,
        creator: report_teammate,
        company: company,
        title: "Private report goal",
        privacy_level: "only_creator",
        started_at: 1.week.ago
      )
      EngagementHealthStatus.create!(
        teammate: report_teammate,
        organization: company,
        level: "category",
        category: EngagementHealth::CATEGORY_GOAL_CONFIDENCE,
        status: EngagementHealth::WARNING,
        inputs: {},
        computed_at: Time.current
      )
      EngagementHealthStatus.create!(
        teammate: report_teammate,
        organization: company,
        level: "item",
        category: EngagementHealth::CATEGORY_GOAL_CONFIDENCE,
        entity_type: "Goal",
        entity_id: goal.id,
        status: EngagementHealth::WARNING,
        inputs: { "goal_state" => "active", "name" => goal.title },
        computed_at: Time.current
      )

      get organization_goals_health_path(company), params: { manager_id: "my_direct_employees" }
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Report Employee")
      expect(response.body).to include("Total Active Employees")
      expect(response.body).to include("Active: 1")
      expect(response.body).to include("Warning")
    end
  end

  describe "GET /organizations/:organization_id/goals_health_export" do
    it "returns CSV attachment" do
      get organization_goals_health_export_path(company)
      expect(response).to have_http_status(:success)
      expect(response.content_type).to include("text/csv")
      expect(response.headers["Content-Disposition"]).to include("attachment")
    end
  end

  describe "GET /organizations/:organization_id/goals_health_employee_summary_export" do
    it "returns CSV attachment" do
      get organization_goals_health_employee_summary_export_path(company)
      expect(response).to have_http_status(:success)
      expect(response.content_type).to include("text/csv")
      expect(response.headers["Content-Disposition"]).to include("attachment")
    end
  end

  describe "POST /organizations/:organization_id/goals_health_nudge" do
    let(:company) { create(:organization, :company, :with_slack_config) }
    let(:manager_person) { create(:person, first_name: "Mgr", last_name: "One") }
    let(:manager_teammate) do
      create(:teammate, person: manager_person, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil)
    end
    let(:report_teammate) do
      create(:teammate, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil)
    end

    before do
      create(:employment_tenure, teammate: teammate, company: company, started_at: 2.months.ago)
      create(:employment_tenure, teammate: manager_teammate, company: company, manager_teammate: teammate, started_at: 2.months.ago)
      create(:employment_tenure, teammate: report_teammate, company: company, manager_teammate: manager_teammate, started_at: 1.month.ago)
      create(:teammate_identity, :slack, teammate: teammate, uid: "U_VIEWER")
      create(:teammate_identity, :slack, teammate: manager_teammate, uid: "U_MGR")
    end

    it "sends a manager-only nudge and redirects with notice" do
      slack_service = instance_double(SlackService)
      allow(SlackService).to receive(:new).with(company).and_return(slack_service)
      allow(slack_service).to receive(:open_or_create_group_dm) do |user_ids:|
        expect(user_ids).to match_array(%w[U_VIEWER U_MGR])
        { success: true, channel_id: "G123" }
      end
      allow(slack_service).to receive(:post_message) do |notification_id|
        Notification.find(notification_id).update!(status: "sent_successfully", message_id: "9.9")
        { success: true, message_id: "9.9" }
      end

      expect do
        post organization_goals_health_nudge_path(company),
             params: {
               manager_id: "CompanyTeammate_#{manager_teammate.id}",
               recipient_scope: "manager"
             }
      end.to change(Notification.where(notification_type: "health_nudge"), :count)

      expect(response).to redirect_to(
        organization_goals_health_path(company, manager_id: "CompanyTeammate_#{manager_teammate.id}")
      )
      expect(flash[:notice]).to eq("Goals Health nudge sent.")
      main = Notification.where(notification_type: "health_nudge", main_thread_id: nil).last
      expect(main.metadata["health_object"]).to eq("goals_health")
      expect(main.metadata["recipient_scope"]).to eq("manager")
    end

    it "sends a manager_and_skip nudge when requested" do
      slack_service = instance_double(SlackService)
      allow(SlackService).to receive(:new).with(company).and_return(slack_service)
      allow(slack_service).to receive(:open_or_create_group_dm) do |user_ids:|
        expect(user_ids).to match_array(%w[U_VIEWER U_MGR])
        { success: true, channel_id: "G456" }
      end
      allow(slack_service).to receive(:post_message) do |notification_id|
        Notification.find(notification_id).update!(status: "sent_successfully", message_id: "8.8")
        { success: true, message_id: "8.8" }
      end

      post organization_goals_health_nudge_path(company),
           params: {
             manager_id: "CompanyTeammate_#{manager_teammate.id}",
             recipient_scope: "manager_and_skip"
           }

      expect(response).to redirect_to(
        organization_goals_health_path(company, manager_id: "CompanyTeammate_#{manager_teammate.id}")
      )
      expect(flash[:notice]).to eq("Goals Health nudge sent.")
      expect(Notification.where(notification_type: "health_nudge").last.metadata["health_object"]).to eq("goals_health")
      expect(Notification.where(notification_type: "health_nudge").last.metadata["recipient_scope"]).to eq("manager_and_skip")
    end

    it "rejects non-concrete manager filters" do
      post organization_goals_health_nudge_path(company),
           params: { manager_id: "everyone", recipient_scope: "manager" }
      expect(response).to redirect_to(organization_goals_health_path(company, manager_id: "everyone"))
      expect(flash[:alert]).to include("specific manager")
    end
  end

  describe "POST /organizations/:organization_id/goals_health_refresh_all" do
    include ActiveJob::TestHelper

    it "enqueues Gruuv Health refresh for filtered teammates" do
      expect {
        post organization_goals_health_refresh_all_path(company), params: { manager_id: "just_me" }
      }.to have_enqueued_job(EngagementHealthRefreshJob).with(teammate.id)
      expect(response).to redirect_to(organization_goals_health_path(company, manager_id: "just_me"))
    end
  end
end
