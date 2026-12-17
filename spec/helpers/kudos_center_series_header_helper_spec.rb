# frozen_string_literal: true

require "rails_helper"

RSpec.describe KudosCenterSeriesHeaderHelper, type: :helper do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:company_teammate, person: person, organization: organization) }

  before do
    without_partial_double_verification do
      allow(helper).to receive(:current_organization).and_return(organization)
      allow(helper).to receive(:current_company_teammate).and_return(teammate)
      allow(helper).to receive(:company_label_plural).with("kudos_point", "Kudos Point").and_return("Kudos Points")
    end
  end

  describe "#kudos_center_series_members" do
    it "lists Directory first, then Center pages, then the My Balance jump" do
      members = helper.kudos_center_series_members(organization)

      expect(members.map { |member| member[:key] }).to eq(
        %i[directory rewards_catalog leaderboard bank economy my_balance]
      )
      expect(members.first[:path]).to eq(organization_kudos_points_center_path(organization))
      expect(members.map { |member| member[:label] }).to eq(
        ["Directory", "Rewards Catalog", "Kudos Points Leader Board", "Kudos Points Bank", "Kudos Points Economy", "My Balance"]
      )
      expect(members.last[:path]).to eq(kudos_points_organization_company_teammate_path(organization, teammate))
    end
  end

  describe "#kudos_center_series_current_key" do
    it "maps each series page" do
      allow(helper).to receive(:controller_path).and_return("organizations/kudos_points_center")
      allow(helper).to receive(:action_name).and_return("show")
      expect(helper.kudos_center_series_current_key).to eq(:directory)
      expect(helper.kudos_center_series_page?).to eq(true)

      allow(helper).to receive(:controller_path).and_return("organizations/kudos_rewards/rewards")
      allow(helper).to receive(:action_name).and_return("index")
      expect(helper.kudos_center_series_current_key).to eq(:rewards_catalog)

      allow(helper).to receive(:controller_path).and_return("organizations/kudos_rewards/leaderboard")
      allow(helper).to receive(:action_name).and_return("show")
      expect(helper.kudos_center_series_current_key).to eq(:leaderboard)

      allow(helper).to receive(:controller_path).and_return("organizations/kudos_rewards/bank_awards")
      allow(helper).to receive(:action_name).and_return("index")
      expect(helper.kudos_center_series_current_key).to eq(:bank)

      allow(helper).to receive(:controller_path).and_return("organizations/kudos_rewards/economy")
      allow(helper).to receive(:action_name).and_return("edit")
      expect(helper.kudos_center_series_current_key).to eq(:economy)
    end

    it "is not a series page on a reward record or My Balance" do
      allow(helper).to receive(:controller_path).and_return("organizations/kudos_rewards/rewards")
      allow(helper).to receive(:action_name).and_return("show")
      expect(helper.kudos_center_series_page?).to eq(false)
      expect(helper.kudos_center_series_current_key).to eq(:directory)

      allow(helper).to receive(:controller_path).and_return("organizations/company_teammates")
      allow(helper).to receive(:action_name).and_return("kudos_points")
      helper.instance_variable_set(:@selected_teammate, teammate)
      expect(helper.kudos_center_series_page?).to eq(false)
      expect(helper.kudos_center_own_balance_page?).to eq(true)
      expect(helper.kudos_center_nav_active?).to eq(true)
    end

    it "does not treat someone else's balance as the Center nav item" do
      other = create(:company_teammate, organization: organization)
      allow(helper).to receive(:controller_path).and_return("organizations/company_teammates")
      allow(helper).to receive(:action_name).and_return("kudos_points")
      helper.instance_variable_set(:@selected_teammate, other)

      expect(helper.kudos_center_own_balance_page?).to eq(false)
      expect(helper.kudos_center_nav_active?).to eq(false)
    end
  end

  describe "#kudos_center_series_menu_items" do
    it "marks the current member" do
      items = helper.kudos_center_series_menu_items(organization, current_key: :bank)
      current = items.find { |item| item[:current] }

      expect(current[:key]).to eq(:bank)
      expect(items.count { |item| item[:current] }).to eq(1)
    end
  end
end
