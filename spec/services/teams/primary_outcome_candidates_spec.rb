# frozen_string_literal: true

require "rails_helper"

RSpec.describe Teams::PrimaryOutcomeCandidates do
  let(:organization) { create(:organization) }
  let(:team) { create(:team, company: organization) }
  let(:needed_assignment) { create(:assignment, company: organization, title: "Incident Commander") }
  let!(:need) { create(:team_assignment_need, team: team, assignment: needed_assignment) }
  let!(:needed_outcome) { create(:assignment_outcome, assignment: needed_assignment) }

  it "lists needed assignments before member-held assignments that are not attached yet" do
    member = create(:company_teammate, organization: organization, first_employed_at: 1.year.ago, last_terminated_at: nil)
    create(:team_member, team: team, company_teammate: member)
    member_assignment = create(:assignment, company: organization, title: "Docs Maintainer")
    create(:assignment_outcome, assignment: member_assignment, description: "Docs stay current")
    create(:assignment_tenure, teammate: member, assignment: member_assignment, anticipated_energy_percentage: 30)

    rows = described_class.new(team).rows

    expect(rows.map { |row| row.assignment.title }).to eq(["Incident Commander", "Docs Maintainer"])
    expect(rows.first.held_by_members).to eq(false)
    expect(rows.second.held_by_members).to eq(true)
  end

  it "includes needed assignments that have no outcomes" do
    empty_assignment = create(:assignment, company: organization, title: "On-call Support")
    create(:team_assignment_need, team: team, assignment: empty_assignment)

    rows = described_class.new(team).rows
    empty_row = rows.find { |row| row.assignment == empty_assignment }

    expect(empty_row).to be_present
    expect(empty_row.outcomes).to be_empty
  end

  it "does not list assignments held only by people outside the team" do
    outsider = create(:company_teammate, organization: organization, first_employed_at: 1.year.ago, last_terminated_at: nil)
    outsider_assignment = create(:assignment, company: organization, title: "Outside Work")
    create(:assignment_tenure, teammate: outsider, assignment: outsider_assignment, anticipated_energy_percentage: 30)

    rows = described_class.new(team).rows

    expect(rows.map(&:assignment)).to eq([needed_assignment])
  end
end
