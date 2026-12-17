# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::KudosRewards::Leaderboard", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { create(:company_teammate, person: person, organization: organization) }

  before do
    teammate
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET /organizations/:organization_id/kudos_rewards/leaderboard" do
    it "returns success with series header, page help, and standings" do
      get organization_kudos_rewards_leaderboard_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Switch Center page")
      expect(response.body).to include("Kudos Points Leader Board")
      expect(response.body).to include("kudosLeaderboardPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Top 10 Gifters")
      expect(response.body).to include("Last 90 days")
    end
  end
end
