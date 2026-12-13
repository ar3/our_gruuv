# frozen_string_literal: true

require "rails_helper"

RSpec.describe Abilities::IndexFilterDisplay do
  let(:organization) { create(:organization, :company) }
  let(:department) { create(:department, company: organization, name: "Engineering") }

  it "labels attained, required_for, and departments without raw ids" do
    pills = described_class.pills(
      organization: organization,
      params: {
        attained: "me",
        required_for: "current",
        department_id: department.id
      }
    )
    labels = pills.map(&:label)
    expect(labels).to include(
      "Abilities I've attained",
      "Required for current position",
      "Engineering"
    )
    expect(labels).not_to include("Department #{department.id}")
  end

  it "returns All when only chrome params remain" do
    pills = described_class.pills(
      organization: organization,
      params: { view: "table", sort: "name", direction: "asc", spotlight: "none" }
    )
    expect(pills.map(&:label)).to eq(["All"])
  end
end
