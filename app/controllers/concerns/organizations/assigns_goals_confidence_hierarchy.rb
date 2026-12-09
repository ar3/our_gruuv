# frozen_string_literal: true

module Organizations
  module AssignsGoalsConfidenceHierarchy
    extend ActiveSupport::Concern

    private

    def assign_goals_confidence_hierarchy!(goals, root_goal_ids: nil)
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
        root_goal_ids: root_goal_ids,
        sort: @goal_child_sort.presence || params[:sort].presence || "most_likely_target_date",
        direction: @goal_child_sort_direction.presence || params[:direction]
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
