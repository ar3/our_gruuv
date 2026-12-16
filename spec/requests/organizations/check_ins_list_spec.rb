# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::CheckIns list", type: :request do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, :assigned_employee, person: person, organization: organization) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET /organizations/:organization_id/check_ins" do
    it "renders the Check-ins List with Object×Lens, page help, totals, and Health callout" do
      get organization_check_ins_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Check-ins")
      expect(response.body).to include("checkInsListPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Total required")
      expect(response.body).to include("Healthy")
      expect(response.body).to include("Warning")
      expect(response.body).to include("Needs Attention")
      expect(response.body).to include("Prefer to look at this by employee?")
      expect(response.body).to include("Check out Check-ins Health")
      expect(response.body).to include(organization_check_ins_health_path(organization))
      expect(response.body).to include("Needs work")
      expect(response.body).to include(hub_organization_company_teammate_check_ins_path(organization, "me"))
    end

    it "is the default-nav landing" do
      get organization_start_here_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization_check_ins_path(organization))
      expect(response.body).to include("Check-ins")
    end

    it "lands Everyday Menu on Check-ins List in content-first chrome" do
      UserPreference.for_person(person).update_preference(:nav_layout, "content_first")

      get organization_check_ins_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("content-first-nav")
      expect(response.body).to include(organization_check_ins_path(organization))
    end

    it "can show every required item" do
      get organization_check_ins_path(organization, health: "all")

      expect(response).to have_http_status(:success)
      expect(response.body).to include("All required")
    end

    it "labels Your role as identity and Start check-in when the viewer still owes the item" do
      get organization_check_ins_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Your role")
      expect(response.body).to include(">Employee<")
      expect(response.body).to include("Start check-in")
      expect(response.body).to include("Your role is Employee on your own items and Manager on a direct report.")
      expect(response.body).to include("Next step is Start check-in or Complete as Employee / Complete as Manager while you still owe the item.")
    end

    it "shows Your side is complete and names who is holding the item" do
      manager_person = create(:person, first_name: "Morgan", last_name: "Lee", preferred_name: nil)
      manager = create(:teammate, :assigned_employee, person: manager_person, organization: organization)
      create(:employment_tenure, teammate: manager, company: organization, started_at: 1.year.ago, ended_at: nil)
      teammate.employment_tenures.active.first.update!(manager_teammate: manager)
      tenure = teammate.employment_tenures.active.first
      create(:position_check_in, :employee_completed, teammate: teammate, employment_tenure: tenure, manager_completed_at: nil)

      get organization_check_ins_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Your side is complete")
      expect(response.body).to include("Waiting on #{manager_person.display_name}")
      expect(response.body).to include("bi-check-circle-fill text-success")
      expect(response.body).to include(">Employee<")
      expect(response.body).to include("When your side is done and the other person still owes theirs")
    end
  end

  describe "Check-ins hub stays a teammate page" do
    it "still renders the clarity hub with the teammate header" do
      get hub_organization_company_teammate_check_ins_path(organization, teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Five ways to check in")
      expect(response.body).to include("Switch teammate view")
      expect(response.body).to include("clarityHubPageHelp")
      expect(response.body).not_to include("Switch object")
      expect(response.body).not_to include("Switch page type")
    end
  end
end
