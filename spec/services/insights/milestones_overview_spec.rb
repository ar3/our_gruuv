# frozen_string_literal: true

require "rails_helper"

RSpec.describe Insights::MilestonesOverview do
  let(:company) { create(:organization, :company) }
  let(:ability) { create(:ability, company: company, name: "Systems Thinking") }
  let(:earner) { create(:company_teammate, organization: company) }
  let(:certifier) { create(:company_teammate, organization: company) }
  let(:cosigner) { create(:company_teammate, organization: company) }

  let(:award) do
    create(
      :milestone_award,
      organization: company,
      teammate: earner,
      ability: ability,
      certifying_teammate: certifier,
      cosigning_teammate: cosigner,
      cosigner_signed_at: 2.days.ago
    )
  end

  let!(:milestone) do
    create(
      :teammate_milestone,
      company_teammate: earner,
      ability: ability,
      certifying_teammate: certifier,
      milestone_award: award,
      milestone_level: 4,
      attained_at: 3.days.ago,
      certificate_style: "trophy",
      public_profile_published_at: 2.days.ago,
      told_in_person_at: 2.days.ago
    )
  end

  before do
    Notification.create!(
      notifiable: milestone,
      notification_type: TeammateMilestone::RECIPIENT_DM_NOTIFICATION,
      status: "sent_successfully",
      fallback_text: "Congrats!"
    )

    PageVisit.create!(
      person: earner.person,
      url: "/organizations/#{company.id}/teammate_milestones/#{milestone.id}/certificate",
      visited_at: 1.day.ago,
      visit_count: 3
    )
    PageVisit.create!(
      person: certifier.person,
      url: "/people/#{earner.person.id}/milestones/#{milestone.id}",
      visited_at: 1.day.ago,
      visit_count: 2
    )

    record = lambda do |event_type, actor_person_id = nil|
      TrackedEvents::Recorder.call(
        organization_id: company.id,
        subject_type: "TeammateMilestone",
        subject_id: milestone.id,
        event_type: event_type,
        actor_person_id: actor_person_id
      )
    end
    2.times { record.call(MilestoneCertificates::EventTracker::ANONYMOUS_VIEW) }
    record.call(MilestoneCertificates::EventTracker::SHARE_LINKEDIN_POST, earner.person.id)
    record.call(MilestoneCertificates::EventTracker::SHARE_COPY_PUBLIC_URL, earner.person.id)
  end

  it "aggregates summary, momentum, notifications, and certificate metrics" do
    result = described_class.new(organization: company, range: 30.days.ago..Time.current).call

    expect(result[:summary]).to include(
      total_milestones: 1,
      total_awards: 1,
      unique_earners: 1,
      hall_of_fame_count: 1,
      cosigned_awards: 1,
      cosign_rate: 100
    )

    expect(result[:momentum][:top_awarders].first.person).to eq(certifier.person)
    expect(result[:momentum][:top_cosigners].first.person).to eq(cosigner.person)
    expect(result[:momentum][:abilities_in_motion].first.ability).to eq(ability)

    expect(result[:notifications]).to include(
      total: 1,
      notified_count: 1,
      unnotified_count: 0,
      slack_dm_count: 1,
      hall_post_count: 0,
      told_in_person_count: 1,
      observation_count: 0
    )

    expect(result[:certificates][:public_count]).to eq(1)
    expect(result[:certificates][:public_rate]).to eq(100)
    expect(result[:certificates][:styles].first.key).to eq("trophy")

    expect(result[:certificates][:views]).to include(
      self_views: 3,
      unique_self_viewers: 1,
      teammate_views: 2,
      unique_teammate_viewers: 1,
      anonymous_views: 2,
      total_views: 7
    )
    expect(TrackedEvent.where(event_type: MilestoneCertificates::EventTracker::ANONYMOUS_VIEW).count).to eq(1)
    expect(result[:certificates][:tracked_quarters_label]).to be_present

    expect(result[:certificates][:shares]).to include(
      linkedin_post: 1,
      linkedin_profile: 0,
      copy_public_url: 1,
      device_share: 0,
      total_shares: 2
    )
  end
end
