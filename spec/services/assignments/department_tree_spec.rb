# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assignments::DepartmentTree do
  let(:organization) { create(:organization) }

  it "nests child departments under parents and keeps unfiled assignments separate" do
    parent = create(:department, company: organization, name: "Parent Dept")
    child = create(:department, company: organization, name: "Child Dept", parent_department: parent)
    parent_assignment = create(:assignment, company: organization, department: parent, title: "Parent Assignment")
    child_assignment = create(:assignment, company: organization, department: child, title: "Child Assignment")
    unfiled = create(:assignment, company: organization, title: "Unfiled Assignment")

    tree = described_class.build([parent_assignment, child_assignment, unfiled])

    expect(tree[:unfiled].map(&:title)).to eq(["Unfiled Assignment"])
    expect(tree[:roots].size).to eq(1)

    root = tree[:roots].first
    expect(root.department).to eq(parent)
    expect(root.assignments.map(&:title)).to eq(["Parent Assignment"])
    expect(root.children.size).to eq(1)
    expect(root.children.first.department).to eq(child)
    expect(root.children.first.assignments.map(&:title)).to eq(["Child Assignment"])
  end

  it "includes ancestor folders when only a descendant has assignments" do
    parent = create(:department, company: organization, name: "Ancestor")
    child = create(:department, company: organization, name: "Leaf", parent_department: parent)
    leaf_assignment = create(:assignment, company: organization, department: child, title: "Leaf Assignment")

    tree = described_class.build([leaf_assignment])
    root = tree[:roots].first

    expect(root.department).to eq(parent)
    expect(root.assignments).to be_empty
    expect(root.children.first.department).to eq(child)
    expect(root.children.first.assignments.map(&:title)).to eq(["Leaf Assignment"])
  end
end
