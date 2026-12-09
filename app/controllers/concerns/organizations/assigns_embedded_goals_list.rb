# frozen_string_literal: true

module Organizations
  module AssignsEmbeddedGoalsList
    extend ActiveSupport::Concern

    include Organizations::AssignsGoalsConfidenceHierarchy

    included do
      helper_method :embedded_goals_path_for
    end

    private

    # Resolves view/spotlight for an embedded goals block, optionally persists, and
    # prepares the same data the goals index needs for that style.
    # Returns true when the action already redirected (caller should return).
    def assign_embedded_goals_list!(goals:, surface:, object:, redirect_path:)
      preference = goals_list_preference_service

      if params[:persist].present? && (params[:view].present? || params[:spotlight].present?)
        view = helpers.goal_index_view_style_valid?(params[:view]) ? params[:view].to_s : Goals::EmbeddedListPreference::DEFAULT_VIEW
        spotlight = helpers.goal_index_spotlight_valid?(params[:spotlight]) ? params[:spotlight].to_s : Goals::EmbeddedListPreference::DEFAULT_SPOTLIGHT
        case params[:persist].to_s
        when "object"
          preference.save_object!(surface: surface, object: object, view: view, spotlight: spotlight)
        when "all"
          preference.save_all_lists!(view: view, spotlight: spotlight)
        end
        redirect_to redirect_path
        return true
      end

      resolved = preference.resolve(
        surface: surface,
        object: object,
        view_param: params[:view],
        spotlight_param: params[:spotlight]
      )
      @view_style = resolved.view
      @current_spotlight = resolved.spotlight
      @embedded_goals_preference = resolved
      @goals_list_preference = resolved
      @embedded_goals_surface = surface.to_s
      @embedded_goals_object = object
      @embedded_goals_redirect_path = redirect_path
      @goal_child_sort = params[:sort].presence || "most_likely_target_date"
      @goal_child_sort_direction = params[:direction].presence || "asc"

      @goals = goals
      prepare_embedded_goals_view_data!(@goals)
      assign_embedded_goals_spotlight!(@goals)
      assign_paned_quick_view_selection! if helpers.goal_index_paned_quick_view?(@view_style)
      false
    end

    def assign_paned_quick_view_selection!
      hierarchy = @confidence_hierarchy
      return if hierarchy.blank?

      selected_id = params[:goal].presence
      selected = selected_id.present? ? hierarchy.goal_for(selected_id) : nil
      @paned_quick_view_goal = selected || hierarchy.root_goals.first
    end

    def goals_list_preference_service
      Goals::EmbeddedListPreference.new(
        person: current_person,
        view_valid: ->(v) { helpers.goal_index_view_style_valid?(v) },
        spotlight_valid: ->(s) { helpers.goal_index_spotlight_valid?(s) }
      )
    end

    def prepare_embedded_goals_view_data!(goals)
      relation = goals_as_relation(goals)
      relation = apply_embedded_goals_sorting(relation)

      if @view_style.in?(%w[table cards list spreadsheet])
        relation = relation.includes(:outgoing_links, incoming_links: :parent)
      end

      if @view_style.in?(%w[hierarchical-collapsible hierarchical-collapsible-hidden-checks hierarchical-indented])
        relation = relation.includes(
          prompt_goals: { prompt: :prompt_template },
          goal_associations: :associable
        )
      end

      @goals = relation

      soft_status_views = %w[spreadsheet hierarchical-indented tree network nested] + Goals::HighchartsVizData::CHART_KINDS
      if @view_style.in?(soft_status_views)
        goal_ids = Array(@goals).map(&:id)
        @most_recent_check_ins_by_goal = GoalCheckIn
          .where(goal_id: goal_ids)
          .includes(:confidence_reporter, :goal)
          .recent
          .group_by(&:goal_id)
          .transform_values(&:first)
      end

      if @view_style.in?(%w[hierarchical-collapsible hierarchical-collapsible-hidden-checks])
        @goal_hierarchy = Goals::HierarchyWithCheckInsQuery.new(
          goals: @goals,
          current_person: current_person,
          organization: @organization,
          sort: @goal_child_sort,
          direction: @goal_child_sort_direction
        ).call
        @most_recent_check_ins_by_goal = @goal_hierarchy[:most_recent_check_ins_by_goal]
        @current_week_check_ins_by_goal = @goal_hierarchy[:current_week_check_ins_by_goal]
        @can_check_in_goals = @goal_hierarchy[:can_check_in_goals]
      end

      if helpers.goal_index_confidence_hierarchy_view?(@view_style) || @current_spotlight == "confidence_overview"
        assign_goals_confidence_hierarchy!(@goals, root_goal_ids: @embedded_goals_root_goal_ids)
        @confidence_overview_aggregates = @confidence_hierarchy&.aggregates if @current_spotlight == "confidence_overview"
      end
    end

    def apply_embedded_goals_sorting(relation)
      direction = @goal_child_sort_direction.to_s == "desc" ? :desc : :asc
      case @goal_child_sort.to_s
      when "title"
        relation.order(title: direction)
      when "created_at"
        relation.order(created_at: direction)
      when "earliest_target_date"
        relation.order(earliest_target_date: direction)
      when "latest_target_date"
        relation.order(latest_target_date: direction)
      when "smart_sort"
        relation.order(title: :asc)
      else
        relation.order(most_likely_target_date: direction, title: :asc)
      end
    end

    def assign_embedded_goals_spotlight!(goals)
      case @current_spotlight.to_s
      when "goals_overview"
        @spotlight_stats = helpers.calculate_goals_overview_stats(Array(goals))
      when "track_status"
        @track_status_spotlight = Goals::TrackStatusSpotlight.new(goals: Array(goals)).call
      when "top_priority", "recently_added", "overdue"
        @filter_spotlight = helpers.goal_filter_spotlight_presentation(@current_spotlight, Array(goals))
      when "confidence_overview"
        nil
      end
    end

    def goals_as_relation(goals)
      return goals if goals.is_a?(ActiveRecord::Relation)

      ids = Array(goals).map(&:id)
      policy_scope(Goal).where(id: ids)
    end

    def embedded_goals_path_for(view: nil, spotlight: nil, sort: nil, direction: nil, goal: nil, persist: nil)
      path = @embedded_goals_redirect_path
      query = {
        "view" => view.presence || @view_style,
        "spotlight" => spotlight.presence || @current_spotlight,
        "sort" => sort.presence || @goal_child_sort,
        "direction" => direction.presence || @goal_child_sort_direction
      }
      selected_goal_id = goal.present? ? goal.try(:id) || goal : @paned_quick_view_goal&.id
      query["goal"] = selected_goal_id if selected_goal_id.present? && (view.presence || @view_style).to_s == "paned_quick_view"
      query["persist"] = persist if persist.present?

      uri = URI.parse(path.to_s)
      existing = Rack::Utils.parse_nested_query(uri.query)
      uri.query = existing.merge(query).to_query.presence
      uri.to_s
    end
  end
end
