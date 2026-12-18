# frozen_string_literal: true

require "rails_helper"

RSpec.describe MilestoneAnnouncements::NotifyRecipientService, type: :service do
  let(:company) { create(:organization, :with_slack_config) }
  let(:recipient) { create(:company_teammate, organization: company) }
  let(:certifier) { create(:company_teammate, organization: company) }
  let(:ability) { create(:ability, company: company, name: "Systems Thinking") }
  let(:milestone) do
    create(:teammate_milestone, teammate: recipient, ability: ability, milestone_level: 2,
                                certifying_teammate: certifier, attained_at: Date.current)
  end

  def call
    described_class.call(teammate_milestone: milestone, sent_by: certifier)
  end

  it "errors when the recipient has not connected Slack" do
    result = call

    expect(result).not_to be_ok
    expect(result.error).to include("has not connected Slack")
  end

  it "errors when Slack is not configured" do
    company.slack_configuration&.destroy
    company.reload
    create(:teammate_identity, teammate: recipient, provider: "slack", uid: "URECIPIENT")

    expect(call.error).to eq("Slack is not configured")
  end

  context "when the recipient has Slack" do
    before do
      create(:teammate_identity, teammate: recipient, provider: "slack", uid: "URECIPIENT")
      create(:teammate_identity, teammate: certifier, provider: "slack", uid: "UCERTIFIER")
    end

    it "DMs the recipient with the certifier mention and certificate link" do
      allow_any_instance_of(SlackService).to receive(:post_message).and_return({ success: true, message_id: "1.0" })

      result = call

      expect(result).to be_ok
      notification = milestone.notifications.find_by(notification_type: "milestone_recipient_dm")
      expect(notification.metadata["channel"]).to eq("URECIPIENT")
      expect(notification.metadata["sent_by_teammate_id"]).to eq(certifier.id)
      expect(notification.fallback_text).to include("<@UCERTIFIER> certified you for *Systems Thinking — Milestone 2*")
      expect(notification.fallback_text).to include("/teammate_milestones/#{milestone.id}/certificate|View your certificate")
    end

    it "links to the public certificate when the milestone is public" do
      milestone.update!(public_profile_published_at: Time.current)
      allow_any_instance_of(SlackService).to receive(:post_message).and_return({ success: true, message_id: "1.0" })

      call

      notification = milestone.notifications.last
      expect(notification.fallback_text).to include("/people/#{recipient.person.to_param}/milestones/#{milestone.id}")
    end

    it "returns the Slack error when posting fails" do
      allow_any_instance_of(SlackService).to receive(:post_message).and_return({ success: false, error: "channel_not_found" })

      expect(call.error).to eq("channel_not_found")
    end
  end
end
