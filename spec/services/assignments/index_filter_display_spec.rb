# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assignments::IndexFilterDisplay do
  let(:organization) { create(:organization, :company) }
  let(:department) { create(:department, company: organization, name: "Engineering") }

  it "labels membership and departments without raw ids" do
    pills = described_class.pills(
      organization: organization,
      params: { membership: "possible", departments: "#{department.id},none" }
    )
    labels = pills.map(&:label)
    expect(labels).to include(
      "My possible assignments",
      "Engineering",
      "#{organization.display_name} (No Department)"
    )
    expect(labels).not_to include("Department #{department.id}")
  end

  it "returns All when only chrome params remain" do
    pills = described_class.pills(
      organization: organization,
      params: { view: "table", sort: "title", direction: "asc", spotlight: "none" }
    )
    expect(pills.map(&:label)).to eq(["All"])
  end
end
