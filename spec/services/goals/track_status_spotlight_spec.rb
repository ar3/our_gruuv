# frozen_string_literal: true

require "rails_helper"

RSpec.describe Goals::TrackStatusSpotlight do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) do
    person.company_teammates.find_or_create_by!(organization: organization) do |t|
      t.first_employed_at = nil
      t.last_terminated_at = nil
    end
  end
  let(:as_of) { Date.current }

  def build_active_goal(title:)
    create(
      :goal,
      creator: teammate,
      owner: teammate,
      title: title,
      started_at: 8.weeks.ago,
      most_likely_target_date: Date.current + 2.months,
      earliest_target_date: Date.current,
      latest_target_date: Date.current + 4.months,
      privacy_level: "everyone_in_company"
    )
  end

  it "buckets on-track, off-track, unclear (stale/draft/never), and completed secondary counts" do
    on_track = build_active_goal(title: "On Track Goal")
    create(
      :goal_check_in,
      goal: on_track,
      confidence_percentage: 90,
      check_in_week_start: as_of.beginning_of_week(:monday),
      confidence_reporter: person
    )

    draft = create(
      :goal,
      creator: teammate,
      owner: teammate,
      title: "Draft Goal",
      started_at: nil,
      privacy_level: "everyone_in_company"
    )

    never = build_active_goal(title: "Never Checked")

    stale = build_active_goal(title: "Stale Goal")
    create(
      :goal_check_in,
      goal: stale,
      confidence_percentage: 80,
      check_in_week_start: as_of.beginning_of_week(:monday) - 4.weeks,
      confidence_reporter: person
    )

    hit = build_active_goal(title: "Hit Goal")
    hit.update!(completed_at: Time.current)
    create(
      :goal_check_in,
      goal: hit,
      confidence_percentage: 100,
      check_in_week_start: as_of.beginning_of_week(:monday),
      confidence_reporter: person
    )

    result = described_class.new(goals: [on_track, draft, never, stale, hit], as_of: as_of).call

    expect(result.on_track).to eq(1)
    expect(result.draft).to eq(1)
    expect(result.never_checked).to eq(1)
    expect(result.stale).to eq(1)
    expect(result.unclear).to eq(3)
    expect(result.hit).to eq(1)
    expect(result.completed_in_set).to be true
  end
end
