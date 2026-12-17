# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::KudosRewards::Rewards", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { create(:company_teammate, person: person, organization: organization) }

  before do
    teammate
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET /organizations/:organization_id/kudos_rewards/rewards" do
    it "returns success with series header, page help, and My Redemptions" do
      get organization_kudos_rewards_rewards_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Switch Center page")
      expect(response.body).to include("Rewards Catalog")
      expect(response.body).to include("rewardsCatalogPageHelp")
      expect(response.body).to include("My Redemptions")
      expect(response.body).to include(organization_kudos_rewards_redemptions_path(organization))
    end
  end
end
