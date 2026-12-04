# frozen_string_literal: true

module Organizations
  module AssignsGoalsConfidenceHierarchy
    extend ActiveSupport::Concern

    private

    def assign_goals_confidence_hierarchy!(goals)
      goals = goals.respond_to?(:to_a) ? goals.to_a : Array(goals)
      if goals.empty?
        @confidence_hierarchy = nil
        @confidence_hierarchy_rows = []
        @most_recent_check_ins_by_goal = {}
        @current_week_check_ins_by_goal = {}
        @can_check_in_goals = Set.new
        return
      end

      @confidence_hierarchy = Goals::ConfidenceHierarchy.new(
        goals: goals,
        sort: params[:sort].presence || "most_likely_target_date",
        direction: params[:direction]
      )
      @confidence_hierarchy_rows = @confidence_hierarchy.tree_rows

      hierarchy = Goals::HierarchyWithCheckInsQuery.new(
        goals: goals,
        current_person: current_person,
        organization: @organization
      ).call

      @most_recent_check_ins_by_goal = hierarchy[:most_recent_check_ins_by_goal]
      @current_week_check_ins_by_goal = hierarchy[:current_week_check_ins_by_goal]
      @can_check_in_goals = hierarchy[:can_check_in_goals]
    end
  end
end
