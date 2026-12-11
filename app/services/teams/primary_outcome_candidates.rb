# frozen_string_literal: true

module Teams
  class PrimaryOutcomeCandidates
    Row = Struct.new(:assignment, :outcomes, :held_by_members, keyword_init: true)

    def initialize(team)
      @team = team
    end

    def rows
      needed = needed_assignments
      needed_ids = needed.map(&:id)
      member_only = member_assignments.reject { |assignment| needed_ids.include?(assignment.id) }

      needed.map { |assignment| build_row(assignment, held_by_members: false) } +
        member_only.map { |assignment| build_row(assignment, held_by_members: true) }
    end

    def assignment_ids
      rows.map { |row| row.assignment.id }
    end

    def outcome_ids
      ids = assignment_ids
      return [] if ids.empty?

      AssignmentOutcome.where(assignment_id: ids).pluck(:id)
    end

    private

    def build_row(assignment, held_by_members:)
      Row.new(
        assignment: assignment,
        outcomes: assignment.assignment_outcomes.ordered.to_a,
        held_by_members: held_by_members
      )
    end

    def needed_assignments
      @team.needed_assignments.unarchived
        .includes(:department, :assignment_outcomes)
        .order(:title)
        .to_a
    end

    def member_assignments
      member_ids = @team.team_members.pluck(:company_teammate_id)
      return [] if member_ids.empty?

      held_ids = AssignmentTenure.active_and_given_energy
        .where(teammate_id: member_ids)
        .select(:assignment_id)

      @team.company.assignments.unarchived
        .where(id: held_ids)
        .includes(:department, :assignment_outcomes)
        .order(:title)
        .to_a
    end
  end
end
