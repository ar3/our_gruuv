# frozen_string_literal: true

module Comments
  module CommentableBehaviors
    # Published Clarity blocks use MAAP-like threads: anyone who can see the
    # document can comment and resolve. Comments are not deleted. No Slack.
    class ClarityBlock < Base
      def allows_comments?
        document = commentable.try(:document)
        document.present?
      end

      def allows_resolve?
        true
      end

      def slack_channel_notify?
        false
      end

      def destroy?(_comment, _viewing_teammate)
        false
      end
    end
  end
end
