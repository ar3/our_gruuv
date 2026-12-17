# frozen_string_literal: true

require "rails_helper"

RSpec.describe AgentTools::ListTeammates, type: :service do
  let(:organization) { create(:organization, :company) }
  let(:manager_person) { create(:person, first_name: "Morgan", last_name: "Manager") }
  let(:employee_person) { create(:person, first_name: "Jane", last_name: "Doe") }
  let(:manager) { create(:teammate, person: manager_person, organization: organization) }
  let(:employee) { create(:teammate, person: employee_person, organization: organization) }
  let(:context) do
    AgentTools::Context.new(
      organization: organization,
      person: manager_person,
      company_teammate: manager
    )
  end

  before do
    create(:employment_tenure, teammate: manager, company: organization, started_at: 1.year.ago, ended_at: nil)
    create(:employment_tenure, teammate: employee, company: organization, started_at: 1.year.ago, ended_at: nil, manager_teammate: manager)
    manager.update!(first_employed_at: 1.year.ago)
    employee.update!(first_employed_at: 1.year.ago)
  end

  it "includes Grow by Abilities, calibration, and award fields for a report" do
    result = described_class.call(context: context, query: "Jane", limit: 10)

    expect(result.ok?).to be(true)
    row = result.data[:teammates].find { |teammate| teammate[:name] == employee_person.display_name }
    expect(row).to be_present
    expect(row[:grow_by_abilities_path]).to eq(
      AgentTools::RecordPaths.grow_by_abilities_path(context, employee)
    )
    expect(row[:calibration_path]).to eq(
      AgentTools::RecordPaths.ability_milestone_calibration_path(context, employee)
    )
    expect(row[:has_earned_milestones]).to be(false)
    expect(row[:can_award_milestone]).to be(true)
    expect(row[:award_milestone_blocked_reason]).to be_nil
  end

  it "marks has_earned_milestones when the report already has a milestone" do
    ability = create(:ability, company: organization, created_by: manager_person, updated_by: manager_person)
    create(:teammate_milestone, company_teammate: employee, ability: ability, certifying_teammate: manager, milestone_level: 1)

    result = described_class.call(context: context, query: "Jane", limit: 10)
    row = result.data[:teammates].find { |teammate| teammate[:name] == employee_person.display_name }

    expect(row[:has_earned_milestones]).to be(true)
  end

  it "says the manager cannot award a milestone to themselves" do
    result = described_class.call(context: context, query: "Morgan", limit: 10)
    row = result.data[:teammates].find { |teammate| teammate[:name] == manager_person.display_name }

    expect(row[:can_award_milestone]).to be(false)
    expect(row[:award_milestone_blocked_reason]).to include("yourself")
  end
end
