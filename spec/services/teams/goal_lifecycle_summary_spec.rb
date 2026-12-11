# frozen_string_literal: true

require "rails_helper"

RSpec.describe Teams::GoalLifecycleSummary do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: organization, first_employed_at: 1.year.ago) }
  let(:team) { create(:team, company: organization, name: "Lifecycle") }

  def team_goal(**attrs)
    create(
      :goal,
      {
        creator: teammate,
        owner: team,
        privacy_level: "everyone_in_company",
        goal_type: "qualitative_key_result"
      }.merge(attrs)
    )
  end

  def summarize
    described_class.call(teams: [team], viewer_person: person)[team.id]
  end

  it "groups visible completed goals from the last 90 days by initial confidence" do
    hit = team_goal(title: "Commit hit", started_at: 3.weeks.ago, completed_at: 2.days.ago, initial_confidence: "commit", most_likely_target_date: 1.week.from_now)
    create(:goal_check_in, goal: hit, confidence_percentage: 100)

    late = team_goal(title: "Stretch late", started_at: 4.weeks.ago, completed_at: 1.day.ago, initial_confidence: "stretch", most_likely_target_date: 1.week.ago)
    create(:goal_check_in, goal: late, confidence_percentage: 100)

    miss = team_goal(title: "Transform miss", started_at: 3.weeks.ago, completed_at: 3.days.ago, initial_confidence: "transform")
    create(:goal_check_in, goal: miss, confidence_percentage: 0)

    done = team_goal(title: "Commit done", started_at: 3.weeks.ago, completed_at: 4.days.ago, initial_confidence: "commit")
    create(:goal_check_in, goal: done, confidence_percentage: 40)

    unset = team_goal(title: "Unset hit", started_at: 3.weeks.ago, completed_at: 5.days.ago, initial_confidence: "commit")
    unset.update_column(:initial_confidence, nil)
    create(:goal_check_in, goal: unset, confidence_percentage: 100)

    team_goal(title: "Too old", started_at: 5.months.ago, completed_at: 120.days.ago, initial_confidence: "commit")

    past = summarize[:past]
    groups = past[:groups].index_by { |group| group[:key] }

    expect(groups[:commit][:count]).to eq(2)
    expect(groups[:commit][:hit]).to eq(1)
    expect(groups[:commit][:done]).to eq(1)
    expect(groups[:stretch][:hit_late]).to eq(1)
    expect(groups[:transform][:miss]).to eq(1)
    expect(groups[:unset][:count]).to eq(1)
    expect(groups[:unset][:hit]).to eq(1)
    expect(past[:count]).to eq(5)
  end

  it "hides unset when no completed goal lacks initial confidence" do
    goal = team_goal(title: "Commit only", started_at: 2.weeks.ago, completed_at: 1.day.ago, initial_confidence: "commit")
    create(:goal_check_in, goal: goal, confidence_percentage: 100)

    keys = summarize[:past][:groups].map { |group| group[:key] }
    expect(keys).to eq(%i[commit stretch transform])
  end

  it "summarizes present goals with average confidence and on-track mix" do
    checked = team_goal(title: "Active checked", started_at: 2.weeks.ago, completed_at: nil, initial_confidence: "stretch")
    create(:goal_check_in, goal: checked, confidence_percentage: 80)

    team_goal(title: "Active unchecked", started_at: 1.week.ago, completed_at: nil)

    present = summarize[:present]
    expect(present[:count]).to eq(2)
    expect(present[:average_confidence]).to eq(80)
    expect(present[:mix].values.sum).to eq(2)
    expect(present[:mix][:no_check]).to eq(1)
  end

  it "splits future drafts from scheduled starts and uses the soonest scheduled start" do
    team_goal(title: "Draft one", started_at: nil, completed_at: nil)
    team_goal(title: "Starts later", started_at: 3.weeks.from_now, completed_at: nil)
    team_goal(title: "Starts sooner", started_at: 1.week.from_now, completed_at: nil)

    future = summarize[:future]
    expect(future[:draft_count]).to eq(1)
    expect(future[:scheduled_count]).to eq(2)
    expect(future[:next_start_on]).to eq(1.week.from_now.to_date)
  end

  it "excludes goals the viewer cannot see, member-owned goals, and archived goals" do
    other_person = create(:person)
    other = create(:teammate, person: other_person, organization: organization, first_employed_at: 1.year.ago)
    team_goal(title: "Hidden draft", creator: other, started_at: nil, privacy_level: "only_creator")
    create(:goal, creator: teammate, owner: teammate, title: "Personal", started_at: 1.week.ago, privacy_level: "everyone_in_company")
    team_goal(title: "Archived present", started_at: 1.week.ago, deleted_at: 1.day.ago)

    summary = summarize
    expect(summary[:future][:draft_count]).to eq(0)
    expect(summary[:present][:count]).to eq(0)
  end
end
