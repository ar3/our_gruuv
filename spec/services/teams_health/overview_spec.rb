# frozen_string_literal: true

require "rails_helper"

RSpec.describe TeamsHealth::Overview do
  let(:company) { create(:organization, :company) }
  let(:creator) { create(:teammate, organization: company) }

  def started_team_goal(team, checked_at:)
    goal = create(
      :goal,
      :with_team_owner,
      owner: team,
      creator: creator,
      company: company,
      started_at: 1.week.ago
    )
    create(:goal_check_in, goal: goal, confidence_reporter: creator.person, updated_at: checked_at)
    goal
  end

  it "defaults to long-lived and short-lived teams and scores overall health as the worse indicator" do
    healthy_team = create(:team, company: company, name: "Healthy")
    empty_docs_team = create(:team, company: company, name: "No docs")
    warning_docs_team = create(:team, company: company, name: "Stale docs")
    create(:team, :short_lived, company: company, name: "Launch Crew")
    create(:team, :library_co_owners, company: company, name: "Library owners")
    create(:team, company: company, name: "Archived", deleted_at: Time.current)

    started_team_goal(healthy_team, checked_at: 2.days.ago)
    started_team_goal(empty_docs_team, checked_at: 2.days.ago)
    started_team_goal(warning_docs_team, checked_at: 2.days.ago)
    started_team_goal(Team.find_by!(name: "Launch Crew"), checked_at: 2.days.ago)

    create(
      :document,
      organization: company,
      owner: warning_docs_team,
      title: "Aging playbook",
      kind: "how_to",
      published_at: 70.days.ago,
      verified_at: 70.days.ago
    )
    linked = create(:document, organization: company, owner: creator, title: "Linked only")
    create(:document_link, document: linked, linkable: empty_docs_team)

    result = described_class.new(organization: company).call

    expect(result.team_types).to eq("operating")
    expect(result.total_teams).to eq(4)
    expect(result.rows.map { |row| row.team.name }).to contain_exactly("Healthy", "No docs", "Stale docs", "Launch Crew")

    healthy_row = result.rows.find { |row| row.team == healthy_team }
    empty_docs_row = result.rows.find { |row| row.team == empty_docs_team }
    warning_docs_row = result.rows.find { |row| row.team == warning_docs_team }

    expect(healthy_row.goal_status).to eq(EngagementHealth::HEALTHY)
    expect(healthy_row.doc_status).to eq(EngagementHealth::HEALTHY)
    expect(healthy_row.doc_count).to eq(0)
    expect(healthy_row.overall_status).to eq(EngagementHealth::HEALTHY)

    expect(empty_docs_row.doc_status).to eq(EngagementHealth::HEALTHY)
    expect(empty_docs_row.doc_count).to eq(0)
    expect(empty_docs_row.overall_status).to eq(EngagementHealth::HEALTHY)

    expect(warning_docs_row.goal_status).to eq(EngagementHealth::HEALTHY)
    expect(warning_docs_row.doc_status).to eq(EngagementHealth::WARNING)
    expect(warning_docs_row.doc_count).to eq(1)
    expect(warning_docs_row.overall_status).to eq(EngagementHealth::WARNING)

    expect(result.healthy_count).to eq(3)
    expect(result.warning_count).to eq(1)
    expect(result.needs_attention_count).to eq(0)
  end

  it "includes special team types when asked and uses worst owned-doc status" do
    library_team = create(:team, :library_co_owners, company: company, name: "Library owners")
    started_team_goal(library_team, checked_at: 2.days.ago)
    create(
      :document,
      organization: company,
      owner: library_team,
      title: "Fresh playbook",
      kind: "how_to",
      published_at: 2.days.ago,
      verified_at: 2.days.ago
    )
    create(
      :document,
      organization: company,
      owner: library_team,
      title: "Stale playbook",
      kind: "how_to",
      published_at: 100.days.ago,
      verified_at: 100.days.ago
    )

    result = described_class.new(organization: company, team_types: "all").call
    row = result.rows.find { |candidate| candidate.team == library_team }

    expect(result.team_types).to eq("all")
    expect(row.doc_count).to eq(2)
    expect(row.doc_status).to eq(EngagementHealth::NEEDS_ATTENTION)
    expect(row.overall_status).to eq(EngagementHealth::NEEDS_ATTENTION)
  end

  it "keeps Goal Confidence as Needs Attention when a team has no scored goals" do
    team = create(:team, company: company, name: "Draft only")
    create(:goal, :with_team_owner, owner: team, creator: creator, company: company, started_at: nil)

    row = described_class.new(organization: company).call.rows.first

    expect(row.goals_empty).to eq(true)
    expect(row.goal_status).to eq(EngagementHealth::NEEDS_ATTENTION)
    expect(row.doc_status).to eq(EngagementHealth::HEALTHY)
    expect(row.overall_status).to eq(EngagementHealth::NEEDS_ATTENTION)
  end
end
