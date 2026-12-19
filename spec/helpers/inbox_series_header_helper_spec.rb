# frozen_string_literal: true

require "rails_helper"

RSpec.describe InboxSeriesHeaderHelper, type: :helper do
  let(:organization) { create(:organization, :company) }

  before do
    without_partial_double_verification do
      allow(helper).to receive(:company_label_for).and_return("Get Shit Done")
      allow(helper).to receive(:policy).with(organization).and_return(double(check_ins_health?: true))
    end
  end

  describe "#inbox_series_members" do
    it "lists All inboxes first, then the series pages including Acknowledgement nudges" do
      members = helper.inbox_series_members(organization)

      expect(members.map { |member| member[:key] }).to eq(
        %i[all get_shit_done something_interesting coach_inbox maap_cleanup_inbox milestone_integrity expectations_compliance acknowledgement_nudges]
      )
      expect(members.first[:path]).to eq(organization_inboxes_path(organization))
      expect(members.map { |member| member[:label] }).to include("All inboxes", "Get Shit Done", "Coach Inbox", "Expectations Compliance", "Acknowledgement nudges")
    end
  end

  describe "#inbox_series_current_key" do
    it "maps each series page" do
      allow(helper).to receive(:controller_path).and_return("organizations/inboxes")
      allow(helper).to receive(:action_name).and_return("show")
      expect(helper.inbox_series_current_key).to eq(:all)
      expect(helper.inbox_series_page?).to eq(true)

      allow(helper).to receive(:controller_path).and_return("organizations/get_shit_done")
      allow(helper).to receive(:action_name).and_return("something_interesting")
      expect(helper.inbox_series_current_key).to eq(:something_interesting)

      allow(helper).to receive(:controller_path).and_return("organizations/expectations_compliance")
      allow(helper).to receive(:action_name).and_return("index")
      expect(helper.inbox_series_current_key).to eq(:expectations_compliance)
    end

    it "is not a series page outside the series" do
      allow(helper).to receive(:controller_path).and_return("organizations/start_here")
      allow(helper).to receive(:action_name).and_return("show")
      expect(helper.inbox_series_page?).to eq(false)
      expect(helper.inbox_series_current_key).to eq(:all)
    end
  end

  describe "#inbox_series_menu_items" do
    it "marks the current member" do
      items = helper.inbox_series_menu_items(organization, current_key: :coach_inbox)
      current = items.find { |item| item[:current] }

      expect(current[:key]).to eq(:coach_inbox)
      expect(items.count { |item| item[:current] }).to eq(1)
    end
  end
end
