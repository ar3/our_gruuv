# frozen_string_literal: true

module MilestoneAnnouncements
  # Slack DM to the recipient with a link to their certificate.
  class NotifyRecipientService
    def self.call(...) = new(...).call

    def initialize(teammate_milestone:, sent_by:)
      @milestone = teammate_milestone
      @sent_by = sent_by
      @parts = MessageParts.new(teammate_milestone)
    end

    def call
      company = @parts.company
      recipient = @parts.recipient
      return Result.err("Slack is not configured") unless company.slack_configured?
      return Result.err("#{recipient.person.casual_name} has not connected Slack") if recipient.slack_user_id.blank?

      text = message_text
      notification = @milestone.notifications.create!(
        notification_type: TeammateMilestone::RECIPIENT_DM_NOTIFICATION,
        status: "preparing_to_send",
        metadata: { channel: recipient.slack_user_id, sent_by_teammate_id: @sent_by.id },
        rich_message: [{ type: "section", text: { type: "mrkdwn", text: text } }],
        fallback_text: text
      )

      result = SlackService.new(company).post_message(notification.id)
      result[:success] ? Result.ok(notification) : Result.err(result[:error])
    rescue StandardError => e
      Result.err(e.message)
    end

    private

    def message_text
      casual = @parts.escape(@parts.recipient.person.casual_name)
      certified_by = @parts.mention(@parts.certifier)
      cosigned = @parts.cosigner ? " Co-signed by #{@parts.mention(@parts.cosigner)}." : ""

      ":tada: *Congratulations, #{casual}!*\n\n" \
        "#{certified_by} certified you for *#{@parts.escape(@parts.certificate_name)}*.#{cosigned}\n\n" \
        "<#{@parts.certificate_url}|View your certificate>"
    end
  end
end
