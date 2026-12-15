# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assignments::DepartmentTree do
  let(:organization) { create(:organization) }

  it "delegates to Organizations::DepartmentGroupedTree for assignments" do
    parent = create(:department, company: organization, name: "Parent Dept")
    child = create(:department, company: organization, name: "Child Dept", parent_department: parent)
    parent_assignment = create(:assignment, company: organization, department: parent, title: "Parent Assignment")
    child_assignment = create(:assignment, company: organization, department: child, title: "Child Assignment")
    unfiled = create(:assignment, company: organization, title: "Unfiled Assignment")

    tree = described_class.build([parent_assignment, child_assignment, unfiled])

    expect(tree[:unfiled].map(&:title)).to eq(["Unfiled Assignment"])
    root = tree[:roots].first
    expect(root.department).to eq(parent)
    expect(root.items.map(&:title)).to eq(["Parent Assignment"])
    expect(root.children.first.items.map(&:title)).to eq(["Child Assignment"])
  end
end
