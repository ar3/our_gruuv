# frozen_string_literal: true

require "rails_helper"

RSpec.describe Seats::QuickViewTree do
  let(:organization) { create(:organization) }
  let(:major_level) { create(:position_major_level) }

  it "nests departments and keeps unfiled titles separate" do
    parent = create(:department, company: organization, name: "Parent")
    child = create(:department, company: organization, name: "Child", parent_department: parent)
    nested_title = create(:title, company: organization, department: child,
                                  position_major_level: major_level, external_title: "Nested")
    nested_seat = create(:seat, :open, title: nested_title)
    unfiled_title = create(:title, company: organization, position_major_level: major_level,
                                   external_title: "Unfiled")
    unfiled_seat = create(:seat, :open, title: unfiled_title)

    nested_seat.association(:title).target = nested_title
    unfiled_seat.association(:title).target = unfiled_title

    tree = described_class.build([nested_seat, unfiled_seat])

    expect(tree[:unfiled].map { |node| node.title.id }).to eq([unfiled_title.id])
    expect(tree[:roots].map { |node| node.department.id }).to eq([parent.id])
    child_node = tree[:roots].first.children.first
    expect(child_node.department.id).to eq(child.id)
    expect(child_node.titles.map { |node| node.title.id }).to eq([nested_title.id])
    expect(child_node.titles.first.seats.map(&:id)).to eq([nested_seat.id])
  end
end
