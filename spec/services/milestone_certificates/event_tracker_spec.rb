# frozen_string_literal: true

require "rails_helper"

RSpec.describe MilestoneCertificates::EventTracker do
  include ActiveJob::TestHelper

  let(:company) { create(:organization, :company) }
  let(:teammate) { create(:company_teammate, organization: company) }
  let(:ability) { create(:ability, company: company) }
  let(:certifier) { create(:company_teammate, organization: company) }
  let(:milestone) do
    create(:teammate_milestone, company_teammate: teammate, ability: ability, certifying_teammate: certifier)
  end

  def fake_request(get: true, user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", headers: {})
    instance_double(ActionDispatch::Request, get?: get, user_agent: user_agent, headers: headers)
  end

  describe ".track_anonymous_view" do
    it "enqueues a tracked event for normal browser GET requests" do
      expect {
        expect(described_class.track_anonymous_view(teammate_milestone: milestone, request: fake_request)).to be(true)
      }.to have_enqueued_job(TrackedEventJob).with(hash_including(
        organization_id: company.id,
        subject_type: "TeammateMilestone",
        subject_id: milestone.id,
        event_type: described_class::ANONYMOUS_VIEW,
        actor_person_id: nil
      ))
    end

    it "ignores bots and crawlers" do
      bot_request = fake_request(user_agent: "LinkedInBot/1.0 (+http://www.linkedin.com)")
      expect {
        expect(described_class.track_anonymous_view(teammate_milestone: milestone, request: bot_request)).to be(false)
      }.not_to have_enqueued_job(TrackedEventJob)
    end

    it "ignores prefetch requests" do
      prefetch_request = fake_request(headers: { "Sec-Purpose" => "prefetch" })
      expect {
        expect(described_class.track_anonymous_view(teammate_milestone: milestone, request: prefetch_request)).to be(false)
      }.not_to have_enqueued_job(TrackedEventJob)
    end
  end

  describe ".track_share_action" do
    it "enqueues a tracked event for valid share actions" do
      expect {
        expect(described_class.track_share_action(
          teammate_milestone: milestone,
          action: "linkedin_post",
          actor_person: teammate.person
        )).to be(true)
      }.to have_enqueued_job(TrackedEventJob).with(hash_including(
        subject_id: milestone.id,
        event_type: described_class::SHARE_LINKEDIN_POST,
        actor_person_id: teammate.person.id
      ))
    end

    it "rejects unknown actions" do
      expect {
        expect(described_class.track_share_action(teammate_milestone: milestone, action: "bogus")).to be(false)
      }.not_to have_enqueued_job(TrackedEventJob)
    end
  end
end
