# frozen_string_literal: true

require "rails_helper"

RSpec.describe Llm::InvocationAnalysis do
  it "summarizes calls by purpose, model, and effort" do
    organization = create(:organization)
    2.times do
      LlmInvocation.create!(
        purpose: "ask_og",
        model_id: "us.anthropic.claude-haiku-5-5",
        status: "completed",
        effort: "medium",
        organization: organization,
        input_tokens: 100,
        output_tokens: 20,
        thinking_tokens: 8,
        duration_ms: 1_000,
        cost_micros: 1_000,
        outcome: "completed",
        usage_outcome: "followed_up"
      )
    end
    LlmInvocation.create!(
      purpose: "ask_og",
      model_id: "us.anthropic.claude-haiku-5-5",
      status: "failed",
      effort: "medium",
      organization: organization,
      duration_ms: 3_000,
      cost_micros: 0,
      outcome: "failed"
    )

    row = described_class.call.find { |item| item.purpose == "ask_og" }
    expect(row.count).to eq(3)
    expect(row.effort).to eq("medium")
    expect(row.failure_rate).to eq(33.3)
    expect(row.followed_up_rate).to eq(66.7)
    expect(row.median_duration_ms).to eq(1_000)
    expect(row.average_thinking_tokens).to eq(8.0)
  end
end
