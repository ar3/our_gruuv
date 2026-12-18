# frozen_string_literal: true

require "rails_helper"

RSpec.describe MilestoneAnnouncements::MarkToldInPersonService, type: :service do
  let(:company) { create(:organization) }
  let(:certifier) { create(:company_teammate, organization: company) }
  let(:milestone) do
    create(:teammate_milestone, teammate: create(:company_teammate, organization: company),
                                ability: create(:ability, company: company), milestone_level: 1,
                                certifying_teammate: certifier, attained_at: Date.current)
  end

  it "records who told them and when" do
    expect(described_class.call(teammate_milestone: milestone, told_by: certifier)).to be_ok
    expect(milestone.reload.told_in_person_at).to be_within(5.seconds).of(Time.current)
    expect(milestone.told_in_person_by_teammate).to eq(certifier)
  end

  it "keeps the first record when called again" do
    milestone.update!(told_in_person_at: 2.days.ago, told_in_person_by_teammate: certifier)
    other = create(:company_teammate, organization: company)

    described_class.call(teammate_milestone: milestone, told_by: other)

    expect(milestone.reload.told_in_person_by_teammate).to eq(certifier)
  end
end
