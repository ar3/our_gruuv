# frozen_string_literal: true

module MilestoneAnnouncements
  # Posts the milestone to the company's Milestone Attainment Hall, then thanks
  # the certifier and co-signer in the thread.
  class PostToHallService
    def self.call(...) = new(...).call

    def initialize(teammate_milestone:, posted_by:, publish_to_company: false)
      @milestone = teammate_milestone
      @posted_by = posted_by
      @publish_to_company = publish_to_company
      @parts = MessageParts.new(teammate_milestone)
    end

    def call
      company = @parts.company
      channel_id = company.milestone_attainment_hall_channel_id
      return Result.err("Slack is not configured") unless company.slack_configured?
      return Result.err("No Milestone Attainment Hall channel is configured") if channel_id.blank?
      return Result.err("This milestone was already posted to the Milestone Attainment Hall") if @milestone.hall_post_notification

      unless @milestone.published?
        return Result.err("This milestone is private. Publish it to the company to post it.") unless @publish_to_company

        @milestone.update!(published_at: Time.current, published_by_teammate: @posted_by)
      end

      slack = SlackService.new(company)
      main = create_notification(TeammateMilestone::HALL_POST_NOTIFICATION, channel_id, main_text)
      result = slack.post_message(main.id)
      return Result.err(result[:error]) unless result[:success]

      thread = create_notification(TeammateMilestone::HALL_THREAD_NOTIFICATION, channel_id, thread_text, main_thread: main)
      slack.post_message(thread.id)

      Result.ok(main.reload)
    rescue StandardError => e
      Result.err(e.message)
    end

    private

    def create_notification(type, channel_id, text, main_thread: nil)
      @milestone.notifications.create!(
        notification_type: type,
        status: "preparing_to_send",
        main_thread: main_thread,
        metadata: { channel: channel_id, sent_by_teammate_id: @posted_by.id },
        rich_message: [{ type: "section", text: { type: "mrkdwn", text: text } }],
        fallback_text: text
      )
    end

    def main_text
      ":trophy: #{@parts.mention(@parts.recipient)} earned *#{@parts.escape(@parts.certificate_name)}*!\n\n" \
        "<#{@parts.certificate_url}|View the certificate>"
    end

    def thread_text
      line = "Certified by #{@parts.mention(@parts.certifier)}"
      line += " and co-signed by #{@parts.mention(@parts.cosigner)}" if @parts.cosigner
      "#{line}. Thank you for recognizing this growth."
    end
  end
end
