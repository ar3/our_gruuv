# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Llm::BedrockCostCalculator do
  it 'computes microdollar cost for Haiku token usage' do
    cost = described_class.cost_micros(
      model_id: 'us.anthropic.claude-haiku-4-5-20251001-v1:0',
      input_tokens: 1_000_000,
      output_tokens: 1_000_000
    )
    # $1 input + $5 output = $6 = 6_000_000 micros
    expect(cost).to eq(6_000_000)
  end

  it 'includes cache read tokens at cache rate' do
    cost = described_class.cost_micros(
      model_id: 'us.anthropic.claude-haiku-4-5-20251001-v1:0',
      cached_tokens: 1_000_000
    )
    expect(cost).to eq(100_000) # $0.10
  end

  it 'computes microdollar cost for Haiku 5.5 token usage' do
    cost = described_class.cost_micros(
      model_id: 'us.anthropic.claude-haiku-5-5',
      input_tokens: 1_000_000,
      output_tokens: 1_000_000
    )
    # $0.11 input + $0.55 output = $0.66 = 660_000 micros
    expect(cost).to eq(660_000)
  end

  it 'computes microdollar cost for Sonnet 5.5 token usage' do
    cost = described_class.cost_micros(
      model_id: 'us.anthropic.claude-sonnet-5-5',
      input_tokens: 1_000_000,
      output_tokens: 1_000_000
    )
    # $2.20 input + $11.00 output = $13.20 = 13_200_000 micros
    expect(cost).to eq(13_200_000)
  end

  it 'computes microdollar cost for Nova 2 Lite token usage' do
    cost = described_class.cost_micros(
      model_id: 'us.amazon.nova-2-lite-v1:0',
      input_tokens: 1_000_000,
      output_tokens: 1_000_000
    )
    # $0.30 input + $2.50 output = $2.80 = 2_800_000 micros
    expect(cost).to eq(2_800_000)
  end
end
