# frozen_string_literal: true

# Quarterly tally of one event type on one subject by one actor (nil actor = anonymous).
# Repeats within the quarter increment `count` instead of adding rows.
class TrackedEvent < ApplicationRecord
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

  # Includes every quarter that overlaps the range, so totals can include days outside it.
  scope :overlapping, lambda { |range|
    next all unless range

    where(quarter_start: quarter_start_for(range.begin)..range.end.to_date)
  }

  def self.quarter_start_for(time)
    time.to_date.beginning_of_quarter
  end

  def self.quarter_label(date)
    "Q#{(date.month - 1) / 3 + 1} #{date.year}"
  end

  # "Q4 2026", "Q3–Q4 2026", or "Q4 2025–Q1 2026"
  def self.quarters_label_for(range)
    first = quarter_start_for(range.begin)
    last = quarter_start_for(range.end)
    return quarter_label(first) if first == last
    return "Q#{(first.month - 1) / 3 + 1}–#{quarter_label(last)}" if first.year == last.year

    "#{quarter_label(first)}–#{quarter_label(last)}"
  end
end
