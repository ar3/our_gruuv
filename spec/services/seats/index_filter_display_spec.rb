# frozen_string_literal: true

require "rails_helper"

RSpec.describe Seats::IndexFilterDisplay do
  let(:organization) { create(:organization, :company) }

  it "labels state and has_direct_reports without raw ids" do
    pills = described_class.pills(
      organization: organization,
      params: {
        state: %w[open filled],
        has_direct_reports: "true"
      }
    )
    labels = pills.map(&:label)
    expect(labels).to include("Open / unfilled", "Open / filled", "Has direct reports")
  end

  it "returns All when only chrome params remain" do
    pills = described_class.pills(
      organization: organization,
      params: { view: "table", sort: "title", direction: "asc", spotlight: "none" }
    )
    expect(pills.map(&:label)).to eq(["All"])
  end
end
