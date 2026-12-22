# frozen_string_literal: true

module MilestoneCertificates
  # Certificate-specific event names on top of the generic TrackedEvent tallies.
  class EventTracker
    ANONYMOUS_VIEW = "anonymous_view"
    SHARE_LINKEDIN_POST = "share_linkedin_post"
    SHARE_LINKEDIN_PROFILE = "share_linkedin_profile"
    SHARE_COPY_PUBLIC_URL = "share_copy_public_url"
    SHARE_DEVICE = "share_device"
    SHARE_EVENT_TYPES = [SHARE_LINKEDIN_POST, SHARE_LINKEDIN_PROFILE, SHARE_COPY_PUBLIC_URL, SHARE_DEVICE].freeze

    SHARE_ACTION_MAP = {
      "linkedin_post" => SHARE_LINKEDIN_POST,
      "linkedin_profile" => SHARE_LINKEDIN_PROFILE,
      "copy_public_url" => SHARE_COPY_PUBLIC_URL,
      "copy" => SHARE_COPY_PUBLIC_URL,
      "device_share" => SHARE_DEVICE
    }.freeze

    def self.track_anonymous_view(teammate_milestone:, request:)
      return false unless TrackedEvents::RequestFilter.human_request?(request)

      enqueue(teammate_milestone, ANONYMOUS_VIEW)
    end

    def self.track_share_action(teammate_milestone:, action:, actor_person: nil)
      event_type = SHARE_ACTION_MAP[action.to_s]
      return false unless event_type

      enqueue(teammate_milestone, event_type, actor_person_id: actor_person&.id)
    end

    def self.enqueue(teammate_milestone, event_type, actor_person_id: nil)
      organization_id = teammate_milestone.teammate&.organization_id
      return false unless organization_id

      TrackedEventJob.perform_later(
        organization_id: organization_id,
        subject_type: "TeammateMilestone",
        subject_id: teammate_milestone.id,
        event_type: event_type,
        actor_person_id: actor_person_id,
        occurred_at: Time.current
      )
      true
    end
    private_class_method :enqueue
  end
end
