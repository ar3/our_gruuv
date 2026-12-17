# frozen_string_literal: true

require "rails_helper"

RSpec.describe AgentTools::ListMilestoneAwardDestinations, type: :service do
  let(:organization) { create(:organization, :company) }
  let(:manager_person) { create(:person, first_name: "Morgan", last_name: "Manager") }
  let(:employee_person) { create(:person, first_name: "Jane", last_name: "Doe") }
  let(:manager) { create(:teammate, person: manager_person, organization: organization) }
  let(:employee) { create(:teammate, person: employee_person, organization: organization) }
  let(:ability) do
    create(
      :ability,
      company: organization,
      created_by: manager_person,
      updated_by: manager_person,
      name: "Communication"
    )
  end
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
    ability
  end

  it "requires a query" do
    result = described_class.call(context: context, query: "  ")

    expect(result.ok?).to be(false)
    expect(result.error).to include("query is required")
  end

  it "returns ranking and empty destinations when no employee is named" do
    result = described_class.call(context: context, query: "How should I award a milestone?")

    expect(result.ok?).to be(true)
    expect(result.data[:ranking]).to include("Bulk award")
    expect(result.data[:destinations]).to eq([])
  end

  it "returns teammate growth paths and the teammate ability path when names match" do
    result = described_class.call(
      context: context,
      query: "How should I award a Communication milestone to Jane?"
    )

    expect(result.ok?).to be(true)
    destination = result.data[:destinations].find { |row| row[:name] == employee_person.display_name }
    expect(destination).to be_present
    expect(destination[:has_earned_milestones]).to be(false)
    expect(destination[:calibration_path]).to include("/ability_milestone_calibration")
    expect(destination[:grow_by_abilities_path]).to include("/my_growth/abilities")
    expect(destination[:can_award_milestone]).to be(true)

    ability_page = destination[:abilities].find { |row| row[:ability_name] == "Communication" }
    expect(ability_page[:teammate_ability_path]).to eq(
      AgentTools::RecordPaths.teammate_ability_path(context, employee, ability)
    )
  end
end
