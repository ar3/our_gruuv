# frozen_string_literal: true

module TrackedEvents
  # Increments the quarterly tally for (subject, event_type, actor) in a single upsert.
  class Recorder
    def self.call(...) = new(...).call

    def initialize(organization_id:, subject_type:, subject_id:, event_type:, actor_person_id: nil, occurred_at: Time.current)
      @organization_id = organization_id
      @subject_type = subject_type
      @subject_id = subject_id
      @event_type = event_type.to_s
      @actor_person_id = actor_person_id
      @occurred_at = occurred_at
    end

    def call
      TrackedEvent.upsert_all(
        [{
          organization_id: @organization_id,
          subject_type: @subject_type,
          subject_id: @subject_id,
          actor_person_id: @actor_person_id,
          event_type: @event_type,
          quarter_start: TrackedEvent.quarter_start_for(@occurred_at),
          count: 1,
          first_occurred_at: @occurred_at,
          last_occurred_at: @occurred_at,
          created_at: @occurred_at,
          updated_at: @occurred_at
        }],
        unique_by: :index_tracked_events_on_bucket,
        on_duplicate: Arel.sql(
          "count = tracked_events.count + 1, " \
          "last_occurred_at = EXCLUDED.last_occurred_at, " \
          "updated_at = EXCLUDED.updated_at"
        ),
        record_timestamps: false
      )
    end
  end
end
