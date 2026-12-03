# frozen_string_literal: true

require "rails_helper"

RSpec.describe DepartmentsForSwitcher do
  let(:organization) { create(:organization) }
  let!(:root_b) { create(:department, company: organization, name: "Beta Root") }
  let!(:root_a) { create(:department, company: organization, name: "Alpha Root") }
  let!(:child_a2) { create(:department, company: organization, name: "Zulu Child", parent_department: root_a) }
  let!(:child_a1) { create(:department, company: organization, name: "Alpha Child", parent_department: root_a) }

  it "returns hierarchy order with siblings sorted alphabetically" do
    rows = described_class.call(scope: Department.where(company: organization))
    expect(rows.map { |r| [r.department.name, r.depth] }).to eq([
      ["Alpha Root", 0],
      ["Alpha Child", 1],
      ["Zulu Child", 1],
      ["Beta Root", 0]
    ])
  end
end
