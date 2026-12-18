# frozen_string_literal: true

require "rails_helper"

RSpec.describe MilestoneAnnouncements::PostToHallService, type: :service do
  let(:company) { create(:organization, :with_slack_config) }
  let(:recipient) { create(:company_teammate, organization: company) }
  let(:certifier) { create(:company_teammate, organization: company) }
  let(:ability) { create(:ability, company: company, name: "Systems Thinking") }
  let(:milestone) do
    create(:teammate_milestone, teammate: recipient, ability: ability, milestone_level: 2,
                                certifying_teammate: certifier, attained_at: Date.current,
                                published_at: Time.current, published_by_teammate: certifier)
  end
  let(:channel) { create(:third_party_object, :slack_channel, organization: company, third_party_id: "CHALL") }

  def call(publish_to_company: false)
    described_class.call(teammate_milestone: milestone, posted_by: certifier, publish_to_company: publish_to_company)
  end

  def stub_successful_posts
    allow_any_instance_of(SlackService).to receive(:post_message) do |_svc, id|
      Notification.find(id).update!(status: "sent_successfully", message_id: "17.#{id}")
      { success: true, message_id: "17.#{id}" }
    end
  end

  it "errors when no Hall channel is configured" do
    expect(call.error).to eq("No Milestone Attainment Hall channel is configured")
  end

  context "with a Hall channel" do
    before do
      company.milestone_attainment_hall_channel_id = channel.third_party_id
      create(:teammate_identity, teammate: recipient, provider: "slack", uid: "URECIPIENT")
      create(:teammate_identity, teammate: certifier, provider: "slack", uid: "UCERTIFIER")
    end

    it "posts mentioning the recipient, then thanks the certifier in the thread" do
      stub_successful_posts

      result = call

      expect(result).to be_ok
      main = milestone.notifications.find_by(notification_type: "milestone_hall_post")
      thread = milestone.notifications.find_by(notification_type: "milestone_hall_thread")
      expect(main.metadata["channel"]).to eq("CHALL")
      expect(main.fallback_text).to include("<@URECIPIENT> earned *Systems Thinking — Milestone 2*")
      expect(main.fallback_text).to include("View the certificate")
      expect(thread.main_thread).to eq(main)
      expect(thread.fallback_text).to include("Certified by <@UCERTIFIER>")
    end

    it "mentions the co-signer in the thread" do
      cosigner = create(:company_teammate, organization: company)
      create(:teammate_identity, teammate: cosigner, provider: "slack", uid: "UCOSIGNER")
      award = instance_double(MilestoneAward, cosigned?: true, cosigning_teammate: cosigner)
      allow(milestone).to receive(:milestone_award).and_return(award)
      stub_successful_posts

      call

      thread = milestone.notifications.find_by(notification_type: "milestone_hall_thread")
      expect(thread.fallback_text).to include("and co-signed by <@UCOSIGNER>")
    end

    it "refuses to post twice" do
      stub_successful_posts
      call

      expect(call.error).to include("already posted")
    end

    context "when the milestone is private" do
      before { milestone.update!(published_at: nil, published_by_teammate: nil) }

      it "refuses without the publish confirmation" do
        expect(call.error).to include("This milestone is private")
        expect(milestone.reload).not_to be_published
      end

      it "publishes to the company and posts when confirmed" do
        stub_successful_posts

        expect(call(publish_to_company: true)).to be_ok
        milestone.reload
        expect(milestone).to be_published
        expect(milestone.published_by_teammate).to eq(certifier)
      end
    end
  end
end
