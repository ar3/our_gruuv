# frozen_string_literal: true

# Quarterly tally of one event type on one subject by one actor (nil actor = anonymous).
# Repeats within the quarter increment `count` instead of adding rows.
class TrackedEvent < ApplicationRecord
  include QuarterBucketed

  belongs_to :organization
  belongs_to :subject, polymorphic: true
  belongs_to :actor_person, class_name: "Person", optional: true

  validates :event_type, presence: true
  validates :quarter_start, presence: true
  validates :count, numericality: { greater_than_or_equal_to: 1 }

  scope :for_organization, ->(organization) { where(organization_id: organization.id) }
  scope :for_subject_type, ->(subject_type) { where(subject_type: subject_type) }
  scope :of_type, ->(event_types) { where(event_type: event_types) }
  scope :anonymous, -> { where(actor_person_id: nil) }
end
