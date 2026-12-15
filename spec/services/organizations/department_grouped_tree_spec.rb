# frozen_string_literal: true

require "rails_helper"

RSpec.describe Organizations::DepartmentGroupedTree do
  let(:organization) { create(:organization) }

  it "nests child departments under parents and keeps unfiled records separate" do
    parent = create(:department, company: organization, name: "Parent Dept")
    child = create(:department, company: organization, name: "Child Dept", parent_department: parent)
    parent_ability = create(:ability, company: organization, department: parent, name: "Parent Ability")
    child_ability = create(:ability, company: organization, department: child, name: "Child Ability")
    unfiled = create(:ability, company: organization, name: "Unfiled Ability")

    tree = described_class.build([parent_ability, child_ability, unfiled])

    expect(tree[:unfiled].map(&:name)).to eq(["Unfiled Ability"])
    expect(tree[:roots].size).to eq(1)

    root = tree[:roots].first
    expect(root.department).to eq(parent)
    expect(root.items.map(&:name)).to eq(["Parent Ability"])
    expect(root.children.size).to eq(1)
    expect(root.children.first.department).to eq(child)
    expect(root.children.first.items.map(&:name)).to eq(["Child Ability"])
  end

  it "includes ancestor folders when only a descendant has records" do
    parent = create(:department, company: organization, name: "Ancestor")
    child = create(:department, company: organization, name: "Leaf", parent_department: parent)
    leaf = create(:ability, company: organization, department: child, name: "Leaf Ability")

    tree = described_class.build([leaf])
    root = tree[:roots].first

    expect(root.department).to eq(parent)
    expect(root.items).to be_empty
    expect(root.children.first.department).to eq(child)
    expect(root.children.first.items.map(&:name)).to eq(["Leaf Ability"])
  end
end
