# frozen_string_literal: true

class RequiredAssignmentGaps
  def self.for(teammate:, organization: nil)
    new(teammate: teammate, organization: organization)
  end

  def self.clear_held!(teammate:, assignment:)
    return if teammate.blank? || assignment.blank?

    position = teammate.active_employment_tenure&.position
    return if position.blank?

    RequiredAssignmentKnownForNow.where(
      teammate_id: teammate.id,
      position_id: position.id,
      assignment_id: assignment.id
    ).delete_all
  end

  def self.end_for_position_change!(teammate:, current_position:)
    return if teammate.blank?

    scope = RequiredAssignmentKnownForNow.where(teammate_id: teammate.id)
    if current_position
      scope.where.not(position_id: current_position.id).delete_all
    else
      scope.delete_all
    end
  end

  def initialize(teammate:, organization: nil)
    @teammate = teammate
    @organization = organization
  end

  def position
    @position ||= teammate.active_employment_tenure&.position
  end

  def prune!
    return if teammate.blank?

    records = RequiredAssignmentKnownForNow.where(teammate_id: teammate.id)
    if position.blank?
      records.delete_all
    else
      records.where.not(position_id: position.id).delete_all
      held_ids = held_assignment_ids
      required_ids = required_assignment_ids
      stale_ids = records.where(position_id: position.id).select do |record|
        held_ids.include?(record.assignment_id) || required_ids.exclude?(record.assignment_id)
      end.map(&:id)
      RequiredAssignmentKnownForNow.where(id: stale_ids).delete_all if stale_ids.any?
    end

    reset_memos!
  end

  def required_assignments
    return [] if position.blank?

    @required_assignments ||= position.required_assignments.includes(:assignment).map(&:assignment)
  end

  def required_assignment_ids
    @required_assignment_ids ||= required_assignments.map(&:id)
  end

  def held_assignment_ids
    @held_assignment_ids ||= teammate.assignment_tenures.active.pluck(:assignment_id)
  end

  def missing_assignments
    required_assignments.reject { |assignment| held_assignment_ids.include?(assignment.id) }
  end

  def active_known_for_nows
    return RequiredAssignmentKnownForNow.none if position.blank?

    RequiredAssignmentKnownForNow.active.where(
      teammate_id: teammate.id,
      position_id: position.id
    )
  end

  def known_for_now_by_assignment_id
    @known_for_now_by_assignment_id ||= active_known_for_nows.index_by(&:assignment_id)
  end

  def uncovered_assignments
    missing_assignments.reject { |assignment| known_for_now_by_assignment_id.key?(assignment.id) }
  end

  def uncovered?
    uncovered_assignments.any?
  end

  def reset_memos!
    @position = nil
    @required_assignments = nil
    @required_assignment_ids = nil
    @held_assignment_ids = nil
    @known_for_now_by_assignment_id = nil
  end

  def acknowledge_known_for_now!(assignments:, revisit_on:, acknowledged_by:)
    raise ArgumentError, "Position is required" if position.blank?

    date = parse_revisit_on(revisit_on)

    Array(assignments).each do |assignment|
      record = RequiredAssignmentKnownForNow.find_or_initialize_by(
        teammate: teammate,
        position: position,
        assignment: assignment
      )
      record.revisit_on = date
      record.acknowledged_by_teammate = acknowledged_by
      record.save!
    end
  end

  # Teammate-level write: one date for every currently missing required Assignment.
  def set_known_for_now_for_missing!(revisit_on:, acknowledged_by:)
    prune!
    raise ArgumentError, "Position is required" if position.blank?

    assignments = missing_assignments
    raise ArgumentError, "No missing required Assignments" if assignments.empty?

    acknowledge_known_for_now!(
      assignments: assignments,
      revisit_on: revisit_on,
      acknowledged_by: acknowledged_by
    )
    reset_memos!
  end

  private

  attr_reader :teammate, :organization

  def parse_revisit_on(revisit_on)
    date = revisit_on.presence || RequiredAssignmentKnownForNow.default_revisit_on
    date.is_a?(Date) ? date : Date.parse(date.to_s)
  end
end
