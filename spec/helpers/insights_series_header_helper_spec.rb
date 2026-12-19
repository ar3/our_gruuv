# frozen_string_literal: true

require "rails_helper"

RSpec.describe InsightsSeriesHeaderHelper, type: :helper do
  let(:organization) { create(:organization, :company) }

  before do
    policy_double = double(
      show?: true,
      view_observations?: true,
      view_feedback_requests?: true,
      view_seats?: true,
      view_assignments?: true,
      view_abilities?: true,
      view_aspirations?: true,
      view_goals?: true,
      view_prompts?: true,
      view_titles?: true,
      clarity_library_health?: true,
      check_ins_health?: true
    )
    without_partial_double_verification do
      allow(helper).to receive(:policy).and_return(policy_double)
    end
  end

  describe "#insights_directory_groups" do
    it "groups reports by object and excludes Inbox action queues" do
      groups = helper.insights_directory_groups(organization)
      group_names = groups.map { |g| g[:group] }
      all_keys = groups.flat_map { |g| g[:items].map { |i| i[:key] } }

      expect(group_names).to eq(["Overall", "People & Teams", "Check-ins", "Observations & Feedback", "Goals & Prompts", "MAAP", "Huddles & Library"])
      expect(all_keys).to include(:og_scorecard, :acknowledgements, :check_ins_progress, :goals)
      expect(all_keys).not_to include(:expectations_compliance, :acknowledgement_nudges)
      expect(all_keys.uniq.size).to eq(all_keys.size)
    end
  end

  describe "#insights_series_current_key" do
    it "maps index to :directory and reports to their keys" do
      allow(helper).to receive(:controller_path).and_return("organizations/insights")
      allow(helper).to receive(:action_name).and_return("index")
      expect(helper.insights_series_current_key).to eq(:directory)
      expect(helper.insights_series_page?).to eq(true)

      allow(helper).to receive(:action_name).and_return("acknowledgements")
      expect(helper.insights_series_current_key).to eq(:acknowledgements)
    end
  end
end
