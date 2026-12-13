# frozen_string_literal: true

require "rails_helper"

RSpec.describe Positions::IndexFilterDisplay do
  let(:organization) { create(:organization, :company) }
  let(:department) { create(:department, company: organization, name: "Engineering") }
  let(:pml) { create(:position_major_level) }
  let(:title) { create(:title, company: organization, department: department, position_major_level: pml, external_title: "Engineer") }
  let(:position_level) { create(:position_level, position_major_level: pml, level: "1.1") }

  def labels_for(params)
    described_class.pills(organization: organization, params: params).map(&:label)
  end

  it "shows All when no filters are set" do
    expect(labels_for(view: "table", sort: "name", direction: "asc", spotlight: "none")).to eq(["All"])
  end

  it "labels department, title, level, and version without raw ids" do
    labels = labels_for(
      department: department.id,
      title: title.id,
      position_level: position_level.id,
      major_version: "1"
    )
    expect(labels).to include(department.display_name)
    expect(labels).to include("Engineer")
    expect(labels).to include("Level 1.1")
    expect(labels).to include("v1.x.x")
    expect(labels.join).not_to match(/\b#{department.id}\b/)
  end

  it "labels quick-filter params" do
    labels = labels_for(
      titles_position_count: "exactly_3",
      has_assignments: "without",
      show_archived: "1"
    )
    expect(labels).to include("Titles with 3 positions")
    expect(labels).to include("Positions w/o Assignments")
    expect(labels).to include("Including archived")
  end
end
