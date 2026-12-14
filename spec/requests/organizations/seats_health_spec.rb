# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Seats Health", type: :request do
  let(:company) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) do
    create(:teammate, person: person, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil)
  end
  let(:major_level) { create(:position_major_level) }
  let(:title) { create(:title, company: company, position_major_level: major_level, external_title: "Engineer") }

  before do
    teammate
    sign_in_as_teammate_for_request(person, company)
  end

  describe "GET /organizations/:organization_id/seats_health" do
    it "returns success with object-lens chrome and accuracy sections" do
      create(:seat, :open, title: title, seat_needed_by: Date.current - 2.days)

      get organization_seats_health_path(company)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Seats Health")
      expect(response.body).to include("seatsHealthPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Active teammates without seats")
      expect(response.body).to include("Open seats without job posting URL")
      expect(response.body).to include("Stale open seats without job posting URL")
      expect(response.body).to include("Titles without seats")
      expect(response.body).to include("State / tenure mismatches")
      expect(response.body).to include("Switch object")
      expect(response.body).to include("Switch page type")
      expect(response.body).to include(organization_seats_path(company))
      expect(response.body).to include(organization_insights_seats_path(company))
      expect(response.body).to include("health-dashboard-toolbar")
      expect(response.body).to include("Past due")
    end
  end
end
