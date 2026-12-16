# frozen_string_literal: true

require "rails_helper"

RSpec.describe HuddleSeriesHeaderHelper, type: :helper do
  let(:organization) { create(:organization, :company) }

  describe "#huddle_series_members" do
    it "lists All Huddles first, then the series pages" do
      members = helper.huddle_series_members(organization)

      expect(members.map { |member| member[:key] }).to eq(
        %i[all my_huddles todays_huddles huddles_review]
      )
      expect(members.first[:path]).to eq(organization_huddles_path(organization))
      expect(members.map { |member| member[:label] }).to eq(
        ["All Huddles", "My Huddles", "Today's Huddles", "Huddles Review"]
      )
    end
  end

  describe "#huddle_series_current_key" do
    it "maps each series page" do
      allow(helper).to receive(:controller_path).and_return("organizations/huddles")
      allow(helper).to receive(:action_name).and_return("show")
      expect(helper.huddle_series_current_key).to eq(:all)
      expect(helper.huddle_series_page?).to eq(true)

      allow(helper).to receive(:controller_path).and_return("huddles")
      allow(helper).to receive(:action_name).and_return("my_huddles")
      expect(helper.huddle_series_current_key).to eq(:my_huddles)

      allow(helper).to receive(:controller_path).and_return("huddles")
      allow(helper).to receive(:action_name).and_return("index")
      expect(helper.huddle_series_current_key).to eq(:todays_huddles)

      allow(helper).to receive(:controller_path).and_return("organizations")
      allow(helper).to receive(:action_name).and_return("huddles_review")
      expect(helper.huddle_series_current_key).to eq(:huddles_review)
    end

    it "is not a series page on a huddle record" do
      allow(helper).to receive(:controller_path).and_return("huddles")
      allow(helper).to receive(:action_name).and_return("show")
      expect(helper.huddle_series_page?).to eq(false)
      expect(helper.huddle_series_current_key).to eq(:all)
    end
  end

  describe "#huddle_series_menu_items" do
    it "marks the current member" do
      items = helper.huddle_series_menu_items(organization, current_key: :todays_huddles)
      current = items.find { |item| item[:current] }

      expect(current[:key]).to eq(:todays_huddles)
      expect(items.count { |item| item[:current] }).to eq(1)
    end
  end
end
