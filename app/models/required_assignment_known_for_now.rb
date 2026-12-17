# frozen_string_literal: true

class RequiredAssignmentKnownForNow < ApplicationRecord
  DEFAULT_REVISIT_DAYS = 90

  belongs_to :teammate, class_name: "CompanyTeammate"
  belongs_to :position
  belongs_to :assignment
  belongs_to :acknowledged_by_teammate, class_name: "CompanyTeammate", optional: true

  validates :revisit_on, presence: true
  validates :assignment_id, uniqueness: { scope: [:teammate_id, :position_id] }
  validate :revisit_on_is_today_or_later, on: [:create, :update]

  scope :active, -> { where("revisit_on >= ?", Date.current) }
  scope :due, -> { where("revisit_on < ?", Date.current) }

  def self.default_revisit_on
    Date.current + DEFAULT_REVISIT_DAYS.days
  end

  def active?
    revisit_on.present? && revisit_on >= Date.current
  end

  private

  def revisit_on_is_today_or_later
    return if revisit_on.blank?
    return if revisit_on >= Date.current

    errors.add(:revisit_on, "must be today or later")
  end
end
