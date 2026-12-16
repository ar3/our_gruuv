# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Teams Health", type: :request do
  let(:company) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) do
    create(:teammate, person: person, organization: company, first_employed_at: 1.month.ago, last_terminated_at: nil)
  end

  before do
    teammate
    sign_in_as_teammate_for_request(person, company)
  end

  describe "GET /organizations/:organization_id/teams_health" do
    it "returns success and shows Team Health summary plus team rows" do
      team = create(:team, company: company, name: "Alpha Squad")
      create(:team, :library_co_owners, company: company, name: "Library owners")

      get organization_teams_health_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Teams Health")
      expect(response.body).to include("teamsHealthPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Teams in this view")
      expect(response.body).to include("Healthy")
      expect(response.body).to include("Warning")
      expect(response.body).to include("Needs Attention")
      expect(response.body).to include("Team Goal Confidence")
      expect(response.body).to include("Owned documents")
      expect(response.body).to include("Long-lived and short-lived")
      expect(response.body).to include("All team types")
      expect(response.body).to include("Team types:")
      expect(response.body).to include("Alpha Squad")
      expect(response.body).to include(organization_team_path(company, team))
      expect(response.body).not_to include("Library owners")
      expect(response.body).to include("Switch object")
      expect(response.body).to include("Switch page type")
      expect(response.body).to include(organization_teams_path(company))
      expect(response.body).to include(organization_insights_teams_path(company))
      expect(response.body).to include("health-dashboard-toolbar")
    end

    it "lists special team types when the all-types filter is on" do
      create(:team, company: company, name: "Alpha Squad")
      library_team = create(:team, :library_co_owners, company: company, name: "Library owners")

      get organization_teams_health_path(company, team_types: "all")
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Alpha Squad")
      expect(response.body).to include("Library owners")
      expect(response.body).to include(organization_team_path(company, library_team))
      expect(response.body).to include("All team types")
    end

    it "includes short-lived teams by default and can narrow to one type" do
      create(:team, company: company, name: "Alpha Squad")
      create(:team, :short_lived, company: company, name: "Launch Crew")
      create(:team, :library_co_owners, company: company, name: "Library owners")

      get organization_teams_health_path(company)
      expect(response.body).to include("Alpha Squad")
      expect(response.body).to include("Launch Crew")
      expect(response.body).not_to include("Library owners")
      expect(response.body).to include("Long-lived")
      expect(response.body).to include("Short-lived")

      get organization_teams_health_path(company, team_types: "short_lived")
      expect(response.body).to include("Launch Crew")
      expect(response.body).not_to include("Alpha Squad")
      expect(response.body).to include("Short-lived only")
    end
  end
end
