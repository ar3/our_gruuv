# frozen_string_literal: true

require "rails_helper"

RSpec.describe TrackedEvents::Recorder do
  let(:company) { create(:organization, :company) }
  let(:teammate) { create(:company_teammate, organization: company) }
  let(:ability) { create(:ability, company: company) }
  let(:milestone) { create(:teammate_milestone, company_teammate: teammate, ability: ability, certifying_teammate: teammate) }

  def record(actor_person_id: nil, occurred_at: Time.current)
    described_class.call(
      organization_id: company.id,
      subject_type: "TeammateMilestone",
      subject_id: milestone.id,
      event_type: "anonymous_view",
      actor_person_id: actor_person_id,
      occurred_at: occurred_at
    )
  end

  it "increments one row per subject, event, actor, and quarter" do
    first_time = Time.zone.local(2026, 11, 2, 10)
    later_time = Time.zone.local(2026, 12, 20, 10)

    record(occurred_at: first_time)
    record(occurred_at: later_time)

    expect(TrackedEvent.count).to eq(1)
    event = TrackedEvent.last
    expect(event.count).to eq(2)
    expect(event.quarter_start).to eq(Date.new(2026, 10, 1))
    expect(event.first_occurred_at).to be_within(1.second).of(first_time)
    expect(event.last_occurred_at).to be_within(1.second).of(later_time)
  end

  it "starts a new row for a new quarter or a different actor" do
    record(occurred_at: Time.zone.local(2026, 12, 20))
    record(occurred_at: Time.zone.local(2027, 1, 5))
    record(actor_person_id: teammate.person.id, occurred_at: Time.zone.local(2026, 12, 21))

    expect(TrackedEvent.count).to eq(3)
  end
end

RSpec.describe TrackedEvent do
  describe ".quarters_label_for" do
    it "labels single, same-year, and cross-year quarter spans" do
      expect(described_class.quarters_label_for(Date.new(2026, 10, 5)..Date.new(2026, 12, 20))).to eq("Q4 2026")
      expect(described_class.quarters_label_for(Date.new(2026, 9, 1)..Date.new(2026, 12, 20))).to eq("Q3–Q4 2026")
      expect(described_class.quarters_label_for(Date.new(2026, 11, 1)..Date.new(2027, 1, 20))).to eq("Q4 2026–Q1 2027")
    end
  end

  describe ".overlapping" do
    it "includes every quarter that overlaps the range" do
      company = create(:organization, :company)
      teammate = create(:company_teammate, organization: company)
      milestone = create(:teammate_milestone, company_teammate: teammate, ability: create(:ability, company: company), certifying_teammate: teammate)
      [Date.new(2026, 4, 1), Date.new(2026, 7, 1), Date.new(2026, 10, 1)].each do |quarter|
        described_class.create!(
          organization: company, subject: milestone, event_type: "anonymous_view",
          quarter_start: quarter, count: 1, first_occurred_at: quarter, last_occurred_at: quarter
        )
      end

      range = Time.zone.local(2026, 9, 20)..Time.zone.local(2026, 12, 20)
      expect(described_class.overlapping(range).pluck(:quarter_start)).to contain_exactly(Date.new(2026, 7, 1), Date.new(2026, 10, 1))
    end
  end
end
