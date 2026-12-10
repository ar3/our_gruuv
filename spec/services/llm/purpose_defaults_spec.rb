# frozen_string_literal: true

require "rails_helper"

RSpec.describe Llm::PurposeDefaults do
  it "maps purposes to the agreed effort" do
    expect(described_class.effort_for("ask_og")).to eq("medium")
    expect(described_class.effort_for("teammate_resolve")).to eq("low")
    expect(described_class.effort_for("slack_chunk")).to eq("low")
    expect(described_class.effort_for("seat_suggestion")).to eq("low")
    expect(described_class.effort_for("position_change_eligibility")).to eq("medium")
    expect(described_class.effort_for("transcript_cue_first_pass")).to be_nil
  end

  it "defaults Haiku and Sonnet callers to the 5.5 inference profiles" do
    expect(Llm::TranscriptMomentsExtractor.default_model_id).to include("claude-haiku-5-5")
    expect(Llm::SlackMomentsExtractor.default_model_id).to include("claude-sonnet-5-5")
  end
end
