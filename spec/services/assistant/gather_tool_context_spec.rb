# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assistant::GatherToolContext, type: :service do
  let(:organization) { create(:organization, :company) }
  let(:manager_person) { create(:person, first_name: "Morgan", last_name: "Manager") }
  let(:employee_person) { create(:person, first_name: "Jane", last_name: "Doe") }
  let(:peer_person) { create(:person, first_name: "Pat", last_name: "Peer") }
  let(:manager) { create(:teammate, person: manager_person, organization: organization) }
  let(:employee) { create(:teammate, person: employee_person, organization: organization) }
  let(:peer) { create(:teammate, person: peer_person, organization: organization) }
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
    create(:employment_tenure, teammate: peer, company: organization, started_at: 1.year.ago, ended_at: nil)
    manager.update!(first_employed_at: 1.year.ago)
    employee.update!(first_employed_at: 1.year.ago)
    peer.update!(first_employed_at: 1.year.ago)
    ability
  end

  it "packs teammate award destinations mentioned in the question" do
    packed = described_class.call(
      context: context,
      query: "How should I award a Communication milestone to Jane?"
    )

    award = packed[:milestone_award]
    expect(award[:ranking]).to include("Bulk award")
    destination = award[:destinations].find { |row| row[:name] == employee_person.display_name }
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

  it "leaves destinations empty when the question does not name an employee" do
    packed = described_class.call(context: context, query: "How should I award a milestone?")

    expect(packed[:milestone_award][:destinations]).to eq([])
  end
end
