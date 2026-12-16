# frozen_string_literal: true

require "rails_helper"

RSpec.describe Teams::TeamTypeFilter do
  it "defaults to long-lived and short-lived, including the legacy general key" do
    expect(described_class.from_params({}).key).to eq("operating")
    expect(described_class.from_params(team_types: "general").types).to eq(%w[long_lived short_lived])
  end

  it "treats empty or complete checkbox sets as all team types" do
    expect(described_class.from_customize_params({}).key).to eq("all")
    expect(described_class.from_customize_params(team_types: described_class::TYPES).key).to eq("all")
  end

  it "keeps a custom mix of stored types" do
    filter = described_class.from_params(team_types: %w[short_lived maap_maintainers])
    expect(filter.key).to eq("custom")
    expect(filter.types).to eq(%w[short_lived maap_maintainers])
    expect(filter.query_param).to eq(%w[short_lived maap_maintainers])
  end
end
