# frozen_string_literal: true

require "rails_helper"

RSpec.describe Teams::IndexQuery do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:teammate, organization: organization, first_employed_at: 1.year.ago) }

  it "defaults to long-lived and short-lived teams, goals grouped view, and name sort" do
    long_lived = create(:team, company: organization, name: "Zulu")
    create(:team, :short_lived, company: organization, name: "Launch Crew")
    create(:team, :library_co_owners, company: organization, name: "Hidden special")
    create(:team, company: organization, name: "Alpha")

    result = described_class.call(organization: organization, params: {}, current_teammate: teammate)

    expect(result.view_style).to eq("goals_grouped")
    expect(Teams::IndexQuery::VIEW_STYLES.size).to be <= 20
    expect(Teams::IndexQuery::VIEW_STYLES).to include("quick_view", "outcomes_grouped", "clarity_grouped", "kudos_grouped", "goals_lifecycle_grouped")

    quick = described_class.call(organization: organization, params: { view: "quick_view" }, current_teammate: teammate)
    expect(quick.view_style).to eq("quick_view")
    expect(Teams::IndexQuery::VIEW_STYLES).not_to include("goals_flat", "people_grouped", "people_flat")
    expect(result.team_types).to eq("operating")
    expect(result.teams.map(&:name)).to eq(["Alpha", "Launch Crew", "Zulu"])
    expect(result.teams.map(&:id)).to include(long_lived.id)
  end

  it "filters to one stored type and to custom checkbox mixes" do
    long_lived = create(:team, company: organization, name: "Standing")
    short_lived = create(:team, :short_lived, company: organization, name: "Tiger")
    library = create(:team, :library_co_owners, company: organization, name: "Doc owners")

    long_only = described_class.call(organization: organization, params: { team_types: "long_lived" }, current_teammate: teammate)
    expect(long_only.team_types).to eq("long_lived")
    expect(long_only.teams.map(&:id)).to eq([long_lived.id])

    custom = described_class.call(
      organization: organization,
      params: { team_types: %w[long_lived library_co_owners] },
      current_teammate: teammate
    )
    expect(custom.team_types).to eq("custom")
    expect(custom.teams.map(&:id)).to contain_exactly(long_lived.id, library.id)
    expect(custom.teams.map(&:id)).not_to include(short_lived.id)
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
