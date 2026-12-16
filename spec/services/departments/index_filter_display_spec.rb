# frozen_string_literal: true

require "rails_helper"

RSpec.describe Departments::IndexFilterDisplay do
  let(:organization) { create(:organization) }

  it "returns All when only chrome and selection params remain" do
    pills = described_class.pills(
      organization: organization,
      params: { view: "quick_view", sort: "name", department: "12" }
    )
    expect(pills.map(&:label)).to eq(["All"])
  end

  it "labels name and archived filters without raw ids" do
    pills = described_class.pills(
      organization: organization,
      params: { name: "Ops", show_archived: "1" }
    )
    expect(pills.map(&:label)).to eq(["Name: Ops", "Including archived"])
  end
end
