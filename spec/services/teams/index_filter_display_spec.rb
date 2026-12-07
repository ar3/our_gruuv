# frozen_string_literal: true

require "rails_helper"

RSpec.describe Teams::IndexFilterDisplay do
  it "labels membership and team-type filters without ids" do
    pills = described_class.pills(params: { member_of: "me", team_types: "all", view: "goals_grouped" })
    expect(pills.map(&:label)).to eq(["Just my teams", "All team types"])
  end

  it "returns no pills for default chrome" do
    expect(described_class.pills(params: { view: "goals_grouped", sort: "name" })).to eq([])
  end
end
