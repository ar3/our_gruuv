# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Check-ins Performance", type: :request do
  let(:company) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) do
    create(:teammate, person: person, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil, can_manage_employment: true)
  end

  before do
    teammate
    sign_in_as_teammate_for_request(person, company)
  end

  describe "GET /organizations/:organization_id/check_ins_performance" do
    it "returns success with header, page help, filter, and table signals" do
      get organization_check_ins_performance_path(company)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Check-ins Performance")
      expect(response.body).to include("checkInsPerformancePageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Who to show")
      expect(response.body).to include("Values")
      expect(response.body).to include("Assignment Energy")
      expect(response.body).to include("Assignment Count")
      expect(response.body).to include("Position")
      expect(response.body).to include("Download performance CSV")
      expect(response.body).to include(organization_check_ins_performance_export_path(company, manager_id: "everyone"))
    end
  end

  describe "GET /organizations/:organization_id/check_ins_performance_export" do
    it "downloads a CSV" do
      get organization_check_ins_performance_export_path(company)

      expect(response).to have_http_status(:success)
      expect(response.media_type).to eq("text/csv")
      expect(response.body).to include("Values % Exceeding")
      expect(response.body).to include("Position Last Checked-in Date")
    end
  end

  describe "Check-ins Health other actions link" do
    it "links to Check-ins performance" do
      get organization_check_ins_health_path(company)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Check-ins performance")
      expect(response.body).to include(organization_check_ins_performance_path(company, manager_id: "everyone"))
    end
  end
end
