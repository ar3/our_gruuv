# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Kudos Points Center series", type: :request do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:company_teammate, person: person, organization: organization) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.week.ago, ended_at: nil)
    teammate.update!(first_employed_at: 1.week.ago)
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET /organizations/:organization_id/kudos_points_center" do
    it "renders the series directory with page help and switcher" do
      get organization_kudos_points_center_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Kudos Points Center")
      expect(response.body).to include("Directory")
      expect(response.body).to include("kudosCenterDirectoryPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Rewards Catalog")
      expect(response.body).to include("Kudos Points Leader Board")
      expect(response.body).to include("Kudos Points Bank")
      expect(response.body).to include("Kudos Points Economy")
      expect(response.body).to include("My Balance")
      expect(response.body).to include(organization_kudos_rewards_rewards_path(organization))
      expect(response.body).to include(organization_kudos_rewards_leaderboard_path(organization))
      expect(response.body).to include(organization_kudos_rewards_bank_awards_path(organization))
      expect(response.body).to include(organization_kudos_rewards_economy_path(organization))
      expect(response.body).to include(kudos_points_organization_company_teammate_path(organization, teammate))
    end

    it "is the default-nav and Also Menu landing" do
      get organization_start_here_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization_kudos_points_center_path(organization))
      expect(response.body).to include("Kudos Points Center")
    end

    it "lands Also Menu on Directory in content-first chrome" do
      UserPreference.for_person(person).update_preference(:nav_layout, "content_first")

      get organization_kudos_points_center_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("content-first-nav")
      expect(response.body).to include(organization_kudos_points_center_path(organization))
      expect(response.body).to include("Directory")
    end
  end

  describe "GET Center series pages" do
    it "renders Rewards Catalog with the series switcher, page help, redemptions jump, and Add Reward" do
      get organization_kudos_rewards_rewards_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Kudos Points Center")
      expect(response.body).to include("Rewards Catalog")
      expect(response.body).to include("rewardsCatalogPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("My Redemptions")
      expect(response.body).to include(organization_kudos_rewards_redemptions_path(organization))
      expect(response.body).to include("Add Reward")
    end

    it "renders Leader Board with the series switcher and page help" do
      get organization_kudos_rewards_leaderboard_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Kudos Points Center")
      expect(response.body).to include("Kudos Points Leader Board")
      expect(response.body).to include("kudosLeaderboardPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Top 10 Gifters")
      expect(response.body).to include("Top 10 Recipients")
    end

    it "renders Bank with the series switcher, page help, and Award Points" do
      get organization_kudos_rewards_bank_awards_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Kudos Points Center")
      expect(response.body).to include("Kudos Points Bank")
      expect(response.body).to include("kudosBankPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Award Points")
    end

    it "renders Economy with the series switcher and page help" do
      get edit_organization_kudos_rewards_economy_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Kudos Points Center")
      expect(response.body).to include("Kudos Points Economy")
      expect(response.body).to include("kudosEconomyPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Save economy settings")
    end
  end
end
