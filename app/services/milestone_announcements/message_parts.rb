# frozen_string_literal: true

module MilestoneAnnouncements
  # Shared Slack wording and links for milestone announcement messages.
  class MessageParts
    attr_reader :milestone

    def initialize(milestone)
      @milestone = milestone
    end

    def company
      milestone.teammate.organization.root_company || milestone.teammate.organization
    end

    def recipient
      milestone.teammate
    end

    def certifier
      milestone.certifying_teammate
    end

    def cosigner
      award = milestone.milestone_award
      award&.cosigned? ? award.cosigning_teammate : nil
    end

    def certificate_name
      "#{milestone.ability.name} — #{milestone.milestone_level_display}"
    end

    def certificate_url
      helpers = Rails.application.routes.url_helpers
      path =
        if milestone.public_profile_published?
          helpers.person_milestone_certificate_path(recipient.person, milestone)
        else
          helpers.certificate_organization_teammate_milestone_path(recipient.organization, milestone)
        end
      SlackAbsoluteUrls.absolute(path)
    end

    def mention(teammate)
      return nil unless teammate

      teammate.slack_user_id.present? ? "<@#{teammate.slack_user_id}>" : escape(teammate.person.display_name)
    end

    def escape(text)
      text.to_s.gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;")
    end
  end
end
