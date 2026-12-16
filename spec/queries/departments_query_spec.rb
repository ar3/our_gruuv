# frozen_string_literal: true

require "rails_helper"

RSpec.describe DepartmentsQuery do
  let(:organization) { create(:organization) }

  it "defaults to Quick View, name sort, and no spotlight" do
    query = described_class.new(organization, {})
    expect(query.current_view).to eq("quick_view")
    expect(query.current_sort_field).to eq("name")
    expect(query.current_direction).to eq("asc")
    expect(query.current_spotlight).to eq("none")
  end

  it "includes ancestors when filtering by name" do
    parent = create(:department, company: organization, name: "Parent Dept")
    child = create(:department, company: organization, name: "Needle Child", parent_department: parent)

    query = described_class.new(organization, { name: "Needle" })
    expect(query.departments.map(&:id)).to include(parent.id, child.id)
    expect(query.hierarchy_tree.map { |node| node[:department].id }).to eq([parent.id])
  end
end
