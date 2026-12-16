# frozen_string_literal: true

require "rails_helper"

RSpec.describe Teams::IndexFilterDisplay do
  it "labels membership and team-type filters without ids" do
    pills = described_class.pills(params: { member_of: "me", team_types: "all", view: "goals_grouped" })
    expect(pills.map(&:label)).to eq(["Just my teams", "All team types"])
  end

  it "labels a single preset and a custom type mix" do
    expect(described_class.pills(params: { team_types: "short_lived" }).map(&:label)).to eq(["Short-lived only"])
    expect(described_class.pills(params: { team_types: %w[long_lived library_co_owners] }).map(&:label)).to eq(["Long-lived", "Library co-owners"])
  end

  it "returns no pills for default chrome" do
    expect(described_class.pills(params: { view: "goals_grouped", sort: "name" })).to eq([])
  end

  it "does not turn Quick View selection into a filter pill" do
    expect(described_class.pills(params: { view: "quick_view", team: "12" })).to eq([])
  end
end
