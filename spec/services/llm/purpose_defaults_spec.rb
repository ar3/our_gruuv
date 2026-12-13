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
    haiku = described_class.haiku_55_model_id
    nova_lite = described_class.nova_lite_model_id

    expect(opus).to include("claude-opus-4-6-v1")
    expect(sonnet).to include("claude-sonnet-4-6")
    expect(haiku).to include("claude-haiku-5-5")
    expect(nova_lite).to include("amazon.nova-lite-v1:0")

    described_class::OPUS_46_PURPOSES.each do |purpose|
      expect(described_class.model_id_for(purpose)).to eq(opus)
    end

    described_class::SONNET_46_PURPOSES.each do |purpose|
      expect(described_class.model_id_for(purpose)).to eq(sonnet)
    end

    described_class::HAIKU_55_PURPOSES.each do |purpose|
      expect(described_class.model_id_for(purpose)).to eq(haiku)
    end

    described_class::NOVA_LITE_PURPOSES.each do |purpose|
      expect(described_class.model_id_for(purpose)).to eq(nova_lite)
    end

    expect(Llm::TranscriptMomentsExtractor.default_model_id).to eq(sonnet)
    expect(Llm::SlackMomentsExtractor.default_model_id).to eq(sonnet)
    expect(Llm::TranscriptCueFirstPass.default_model_id).to eq(sonnet)
    expect(Llm::ProgressiveOutcomeTitleSuggester.default_model_id).to eq(sonnet)
    expect(Llm::TranscriptCueRatingsExtractor.model_id).to eq(sonnet)
    expect(Llm::AssignmentOutcomeTypeClassifier.default_model_id).to eq(nova_lite)
    expect(Llm::AssignmentBlobLineClassifier.default_model_id).to eq(nova_lite)
  end
end
