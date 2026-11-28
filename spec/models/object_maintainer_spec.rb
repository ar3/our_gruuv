# frozen_string_literal: true

require "rails_helper"

RSpec.describe ObjectMaintainer, type: :model do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:teammate, :assigned_employee, organization: organization) }
  let(:assignment) { create(:assignment, company: organization) }

  it "links a teammate as maintainer of a maintainable object" do
    membership = described_class.create!(
      maintainable: assignment,
      maintainer: teammate
    )

    expect(membership).to be_persisted
    expect(assignment.maintainers).to include(teammate)
    expect(assignment.maintained_by?(teammate)).to eq(true)
  end

  it "rejects maintainers from another organization" do
    other = create(:teammate, :assigned_employee, organization: create(:organization))

    membership = described_class.new(maintainable: assignment, maintainer: other)
    expect(membership).not_to be_valid
    expect(membership.errors[:maintainer]).to be_present
  end

  it "enforces uniqueness per maintainable object" do
    described_class.create!(maintainable: assignment, maintainer: teammate)
    other = create(:teammate, :assigned_employee, organization: organization)
    duplicate = described_class.new(maintainable: assignment, maintainer: other)
    expect(duplicate).not_to be_valid
  end

  it "treats team members as maintainers" do
    team = create(:team, :maap_maintainers, company: organization)
    create(:team_member, team: team, company_teammate: teammate)
    described_class.create!(maintainable: assignment, maintainer: team)

    expect(assignment.maintained_by?(teammate)).to eq(true)
    expect(described_class.maintained_assignment_ids_for(teammate)).to contain_exactly(assignment.id)
  end

  it "works for positions and abilities" do
    ability = create(:ability, company: organization)
    described_class.create!(maintainable: ability, maintainer: teammate)
    expect(ability.maintainers).to include(teammate)

    major = create(:position_major_level)
    level = create(:position_level, position_major_level: major, level: "1.1")
    title = create(:title, company: organization, position_major_level: major)
    position = create(:position, title: title, position_level: level)
    described_class.create!(maintainable: position, maintainer: teammate)
    expect(position.maintainers).to include(teammate)

    expect(described_class.maintained_assignment_ids_for(teammate)).to eq([])
  end
end
