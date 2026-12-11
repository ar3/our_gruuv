# frozen_string_literal: true

require "rails_helper"

RSpec.describe Teams::IndexQuery do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:teammate, organization: organization, first_employed_at: 1.year.ago) }

  it "defaults to general teams, goals grouped view, and name sort" do
    general = create(:team, company: organization, name: "Zulu")
    create(:team, :library_co_owners, company: organization, name: "Hidden special")
    create(:team, company: organization, name: "Alpha")

    result = described_class.call(organization: organization, params: {}, current_teammate: teammate)

    expect(result.view_style).to eq("goals_grouped")
    expect(Teams::IndexQuery::VIEW_STYLES.size).to be <= 20
    expect(Teams::IndexQuery::VIEW_STYLES).to include("outcomes_grouped", "clarity_grouped", "kudos_grouped", "goals_lifecycle_grouped")
    expect(Teams::IndexQuery::VIEW_STYLES).not_to include("goals_flat", "people_grouped", "people_flat")
    expect(result.team_types).to eq("general")
    expect(result.teams.map(&:name)).to eq(%w[Alpha Zulu])
    expect(result.teams.map(&:id)).to include(general.id)
  end

  it "keeps every member when filtering to just my teams" do
    other = create(:teammate, organization: organization, first_employed_at: 1.year.ago)
    team = create(:team, company: organization, name: "Shared")
    create(:team_member, team: team, company_teammate: teammate)
    create(:team_member, team: team, company_teammate: other)

    result = described_class.call(
      organization: organization,
      params: { member_of: "me" },
      current_teammate: teammate
    )

    expect(result.member_of_me).to eq(true)
    expect(result.teams.map(&:id)).to eq([team.id])
    expect(result.teams.first.team_members.map(&:company_teammate_id)).to contain_exactly(teammate.id, other.id)
  end
end
