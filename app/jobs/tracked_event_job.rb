# frozen_string_literal: true

class TrackedEventJob < ApplicationJob
  queue_as :default

  def perform(organization_id:, subject_type:, subject_id:, event_type:, actor_person_id: nil, occurred_at: nil)
    TrackedEvents::Recorder.call(
      organization_id: organization_id,
      subject_type: subject_type,
      subject_id: subject_id,
      event_type: event_type,
      actor_person_id: actor_person_id,
      occurred_at: occurred_at || Time.current
    )
  rescue ActiveRecord::InvalidForeignKey => e
    Rails.logger.warn("TrackedEventJob skipped: #{e.message}")
  end
end
