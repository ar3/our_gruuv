# frozen_string_literal: true

require "rails_helper"

RSpec.describe GetShitDoneQueryService, "#silent_milestones", type: :service do
  let(:company) { create(:organization) }
  let(:certifier) { create(:company_teammate, organization: company) }
  let(:recipient) { create(:company_teammate, organization: company) }
  let(:ability) { create(:ability, company: company) }
  let(:service) { described_class.new(teammate: certifier) }

  def milestone(level, ability: self.ability, certifying: certifier)
    create(:teammate_milestone, teammate: recipient, ability: ability, milestone_level: level,
                                certifying_teammate: certifying, attained_at: Date.current)
  end

  it "lists only the highest milestone per recipient and ability" do
    milestone(1)
    milestone(2)
    top = milestone(3)

    expect(service.silent_milestones).to contain_exactly(top)
  end

  it "drops the ability entirely when the highest milestone was certified by someone else" do
    milestone(1)
    milestone(2, certifying: create(:company_teammate, organization: company))

    expect(service.silent_milestones).to be_empty
  end

  it "drops milestones told in person" do
    milestone(1).update!(told_in_person_at: Time.current, told_in_person_by_teammate: certifier)

    expect(service.silent_milestones).to be_empty
  end

  it "drops milestones with a successful DM or Hall post" do
    m = milestone(1)
    m.notifications.create!(notification_type: "milestone_recipient_dm", status: "sent_successfully", metadata: { channel: "U1" })

    expect(service.silent_milestones).to be_empty
  end

  it "keeps milestones whose Slack attempt failed" do
    m = milestone(1)
    m.notifications.create!(notification_type: "milestone_hall_post", status: "send_failed", metadata: { channel: "C1" })

    expect(service.silent_milestones).to contain_exactly(m)
  end

  it "drops milestones with a published, non-journal OGO on their moment" do
    m = milestone(1)
    moment = ObservableMoments::CreateAbilityMilestoneMomentService.call(teammate_milestone: m, created_by: certifier.person).value
    create(:observation, observer: certifier.person, company: company, observable_moment: moment,
                         published_at: Time.current, privacy_level: :public_to_company)

    expect(service.silent_milestones).to be_empty
  end

  it "keeps milestones whose moment only has a journal OGO" do
    m = milestone(1)
    moment = ObservableMoments::CreateAbilityMilestoneMomentService.call(teammate_milestone: m, created_by: certifier.person).value
    create(:observation, observer: certifier.person, company: company, observable_moment: moment,
                         published_at: Time.current, privacy_level: :observer_only)

    expect(service.silent_milestones).to contain_exactly(m)
  end

  it "counts silent milestones in the total and hides milestone moments from Observable Moments" do
    m = milestone(1)
    ObservableMoments::CreateAbilityMilestoneMomentService.call(teammate_milestone: m, created_by: certifier.person)

    expect(service.observable_moments).to be_empty
    expect(service.total_pending_count).to eq(1)
    expect(service.pending_category_breakdown).to include({ count: 1, label: "Silent Milestones" })
  end
end
