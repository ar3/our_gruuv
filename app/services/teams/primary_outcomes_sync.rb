# frozen_string_literal: true

module Teams
  class PrimaryOutcomesSync
    def initialize(team:, assignment_outcome_ids:)
      @team = team
      @assignment_outcome_ids = Array(assignment_outcome_ids).map(&:to_i).uniq
    end

    def call
      eligible_ids = eligible_outcome_ids & @assignment_outcome_ids

      ActiveRecord::Base.transaction do
        attach_required_needs_for(eligible_ids)
        remove_unlisted(eligible_ids)
        create_missing(eligible_ids)
      end
    end

    private

    def eligible_outcome_ids
      PrimaryOutcomeCandidates.new(@team).outcome_ids
    end

    def attach_required_needs_for(outcome_ids)
      return if outcome_ids.empty?

      assignment_ids = AssignmentOutcome.where(id: outcome_ids).distinct.pluck(:assignment_id)
      existing_ids = @team.team_assignment_needs.where(assignment_id: assignment_ids).pluck(:assignment_id)

      (assignment_ids - existing_ids).each do |assignment_id|
        @team.team_assignment_needs.create!(assignment_id: assignment_id, need_type: "required")
      end
    end

    def remove_unlisted(ids_to_keep)
      scope = @team.team_primary_outcomes
      if ids_to_keep.any?
        scope.where.not(assignment_outcome_id: ids_to_keep).destroy_all
      else
        scope.destroy_all
      end
    end

    def create_missing(ids_to_keep)
      existing = @team.team_primary_outcomes.pluck(:assignment_outcome_id)
      (ids_to_keep - existing).each do |outcome_id|
        @team.team_primary_outcomes.create!(assignment_outcome_id: outcome_id)
      end
    end
  end
end
