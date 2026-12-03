# frozen_string_literal: true

require "rails_helper"

RSpec.describe TeamsByDepartmentForSwitcher do
  let(:organization) { create(:organization) }
  let!(:dept_b) { create(:department, company: organization, name: "Beta Dept") }
  let!(:dept_a) { create(:department, company: organization, name: "Alpha Dept") }
  let!(:no_dept) { create(:team, company: organization, name: "Zulu Solo", department: nil) }
  let!(:in_b) { create(:team, company: organization, name: "Bravo Team", department: dept_b) }
  let!(:in_a2) { create(:team, company: organization, name: "Charlie Team", department: dept_a) }
  let!(:in_a1) { create(:team, company: organization, name: "Alpha Team", department: dept_a) }

  it "groups by department with no-department first, then alpha departments and names" do
    result = described_class.call(scope: Team.where(company: organization))
    expect(result.keys.map { |d| d&.name }).to eq([nil, "Alpha Dept", "Beta Dept"])
    expect(result[nil].map(&:name)).to eq(["Zulu Solo"])
    expect(result[dept_a].map(&:name)).to eq(["Alpha Team", "Charlie Team"])
    expect(result[dept_b].map(&:name)).to eq(["Bravo Team"])
  end
end
