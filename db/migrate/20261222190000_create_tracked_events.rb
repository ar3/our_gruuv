# frozen_string_literal: true

class CreateTrackedEvents < ActiveRecord::Migration[8.0]
  def change
    create_table :tracked_events do |t|
      t.references :organization, null: false, foreign_key: true
      t.references :subject, polymorphic: true, null: false
      t.references :actor_person, null: true, foreign_key: { to_table: :people }
      t.string :event_type, null: false
      t.date :quarter_start, null: false
      t.integer :count, null: false, default: 1
      t.datetime :first_occurred_at, null: false
      t.datetime :last_occurred_at, null: false
      t.timestamps
    end

    add_index :tracked_events,
              [:subject_type, :subject_id, :event_type, :actor_person_id, :quarter_start],
              unique: true,
              nulls_not_distinct: true,
              name: "index_tracked_events_on_bucket"
    add_index :tracked_events,
              [:organization_id, :subject_type, :event_type, :quarter_start],
              name: "index_tracked_events_on_org_subject_event_quarter"
  end
end
