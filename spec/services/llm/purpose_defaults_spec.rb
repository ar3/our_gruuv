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

  it "defaults each purpose to the recommended callable model" do
    opus = described_class.opus_46_model_id
    sonnet = described_class.sonnet_46_model_id

    expect(opus).to include("claude-opus-4-6-v1")
    expect(sonnet).to include("claude-sonnet-4-6")

    described_class::OPUS_46_PURPOSES.each do |purpose|
      expect(described_class.model_id_for(purpose)).to eq(opus)
    end

    described_class::SONNET_46_PURPOSES.each do |purpose|
      expect(described_class.model_id_for(purpose)).to eq(sonnet)
    end

    expect(Llm::TranscriptMomentsExtractor.default_model_id).to eq(sonnet)
    expect(Llm::SlackMomentsExtractor.default_model_id).to eq(sonnet)
    expect(Llm::TranscriptCueFirstPass.default_model_id).to eq(sonnet)
    expect(Llm::ProgressiveOutcomeTitleSuggester.default_model_id).to eq(sonnet)
    expect(Llm::TranscriptCueRatingsExtractor.model_id).to eq(sonnet)
  end
end
