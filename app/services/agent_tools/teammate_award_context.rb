# frozen_string_literal: true

module AgentTools
  # Grow / calibration / award fields for teammate rows in AgentTools payloads.
  class TeammateAwardContext
    def initialize(context)
      @context = context
      @eligibility = TeammateMilestoneRecipientEligibilityQuery.new(
        awarding_teammate: context.company_teammate,
        organization: context.organization
      )
      @eligible_ids = nil
    end

    def serialize(teammate)
      row = {
        name: teammate.person&.display_name,
        email: teammate.person&.email,
        path: RecordPaths.teammate_path(@context, teammate)
      }
      return row if teammate.blank?

      if can_view_growth?(teammate)
        row[:grow_by_abilities_path] = RecordPaths.grow_by_abilities_path(@context, teammate)
        row[:has_earned_milestones] = teammate.has_milestone_attainments?
        calibration_path = calibration_path_for(teammate)
        row[:calibration_path] = calibration_path if calibration_path.present?
      end

      can_award = can_award?(teammate)
      row[:can_award_milestone] = can_award
      unless can_award
        row[:award_milestone_blocked_reason] = @eligibility.ineligibility_explanation(teammate)
      end
      row
    end

    def teammate_ability_row(teammate, ability)
      {
        teammate_name: teammate.person&.display_name,
        teammate_path: RecordPaths.teammate_path(@context, teammate),
        ability_name: ability.name,
        ability_path: RecordPaths.ability_path(@context, ability),
        teammate_ability_path: RecordPaths.teammate_ability_path(@context, teammate, ability)
      }
    end

    def can_view_teammate_ability?(teammate)
      person = teammate.person
      return false if person.blank?

      Pundit.policy(@context.pundit_user, person).view_check_ins?
    end

    private

    def can_view_growth?(teammate)
      Pundit.policy(@context.pundit_user, teammate).complete_picture?
    end

    def calibration_path_for(teammate)
      calibration = teammate.ability_milestone_calibration || AbilityMilestoneCalibration.new(teammate: teammate)
      return unless Pundit.policy(@context.pundit_user, calibration).show?

      RecordPaths.ability_milestone_calibration_path(@context, teammate)
    end

    def can_award?(teammate)
      eligible_ids.include?(teammate.id)
    end

    def eligible_ids
      @eligible_ids ||= @eligibility.eligible_teammates.pluck(:id).to_set
    end
  end
end
