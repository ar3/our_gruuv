# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Inboxes", type: :request do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, :assigned_employee, person: person, organization: organization) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.week.ago, ended_at: nil)
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET /organizations/:organization_id/inboxes" do
    it "renders the series directory with page help and switcher" do
      get organization_inboxes_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Inboxes")
      expect(response.body).to include("All inboxes")
      expect(response.body).to include("inboxesPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Get Shit Done")
      expect(response.body).to include("Something Interesting")
      expect(response.body).to include("Coach Inbox")
      expect(response.body).to include("MAAP Cleanup Inbox")
      expect(response.body).to include("Milestone Integrity")
      expect(response.body).to include("Expectations Compliance")
      expect(response.body).to include(organization_get_shit_done_path(organization))
      expect(response.body).to include(organization_coach_inbox_path(organization))
      expect(response.body).to include(organization_expectations_compliance_path(organization))
      expect(response.body).not_to include("Insights: Expectations Compliance")
    end

    it "is the default-nav and Everyday landing" do
      get organization_start_here_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization_inboxes_path(organization))
      expect(response.body).to include("Inboxes")
    end
  end

  describe "GET inbox series pages" do
    it "lets an employed teammate open Coach, MAAP Cleanup, Milestone Integrity, and Expectations Compliance" do
      get organization_coach_inbox_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Inboxes")
      expect(response.body).to include("Coach Inbox")

      get organization_maap_cleanup_inbox_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("MAAP Cleanup Inbox")

      get organization_milestone_integrity_inbox_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Milestone Integrity")
      expect(response.body).to include("milestoneIntegrityInboxPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Skipped without co-sign")

      get organization_expectations_compliance_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Expectations Compliance")
      expect(response.body).to include("Inboxes")
    end
  end
end
