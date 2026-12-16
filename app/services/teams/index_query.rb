# frozen_string_literal: true

module Teams
  # Loads the Teams List with the same filter/sort/view/spotlight grain as
  # other modern OG indexes. Membership filters must not clip preloaded members.
  class IndexQuery
    VIEW_STYLES = %w[
      quick_view
      goals_grouped
      goals_titles_grouped
      goals_lifecycle_grouped
      huddle_grouped
      outcomes_grouped
      outcomes_detail_grouped
      assignments_grouped
      clarity_grouped
      maap_grouped
      asana_grouped
      kudos_grouped
    ].freeze
    DEFAULT_VIEW_STYLE = "goals_grouped"
    SORTS = %w[name].freeze
    DEFAULT_SORT = "name"
    DIRECTIONS = %w[asc desc].freeze
    DEFAULT_DIRECTION = "asc"
    SPOTLIGHTS = %w[confidence_overview none].freeze
    DEFAULT_SPOTLIGHT = "confidence_overview"
    TEAM_TYPE_FILTERS = Teams::TeamTypeFilter::PRESETS.keys.freeze
    DEFAULT_TEAM_TYPES = Teams::TeamTypeFilter::DEFAULT_KEY

    Result = Struct.new(
      :teams,
      :teams_by_department,
      :view_style,
      :sort,
      :direction,
      :spotlight,
      :member_of_me,
      :team_types,
      :team_type_filter,
      :confidence_by_team_id,
      :style_data_by_team_id,
      :spotlight_stats,
      keyword_init: true
    )

    def self.call(...)
      new(...).call
    end

    def initialize(organization:, params:, current_teammate:, current_person: nil)
      @organization = organization
      @params = params
      @current_teammate = current_teammate
      @current_person = current_person
    end

    def call
      teams = load_teams
      confidence_by_team_id = confidence_map_for(teams)
      Result.new(
        teams: teams,
        teams_by_department: group_by_department(teams),
        view_style: view_style,
        sort: sort,
        direction: direction,
        spotlight: spotlight,
        member_of_me: member_of_me?,
        team_types: team_types,
        team_type_filter: team_type_filter,
        confidence_by_team_id: confidence_by_team_id,
        style_data_by_team_id: style_data_for(teams),
        spotlight_stats: spotlight_stats_for(teams, confidence_by_team_id)
      )
    end

    def self.normalize(value, allowed, default)
      allowed.include?(value.to_s) ? value.to_s : default
    end

    private

    def load_teams
      scope = Team.for_company(@organization).active
        .includes(:team_members, :company_teammates, :huddles, department: { profile_image_attachment: :blob })
        .with_attached_profile_image

      scope = scope.where(team_type: team_type_filter.types)

      if member_of_me? && @current_teammate
        member_team_ids = TeamMember.where(company_teammate_id: @current_teammate.id).select(:team_id)
        scope = scope.where(id: member_team_ids)
      end

      teams = scope.to_a
      teams.sort_by! { |team| team.name.to_s.downcase }
      teams.reverse! if direction == "desc"
      teams
    end

    def group_by_department(teams)
      grouped = teams.group_by(&:department)
      grouped.sort_by { |dept, _| dept ? [1, dept.display_name.to_s.downcase] : [0, ""] }.to_h
    end

    def style_data_for(teams)
      return {} if teams.empty?

      family = view_style.sub(/_(grouped|flat)\z/, "")
      team_ids = teams.map(&:id)
      data = team_ids.index_with { {} }

      case family
      when "outcomes", "outcomes_detail"
        rows = TeamPrimaryOutcome.where(team_id: team_ids).ordered.includes(assignment_outcome: :assignment)
        rows.group_by(&:team_id).each do |team_id, outcomes|
          data[team_id][:outcomes] = outcomes
        end
      when "assignments"
        needs = TeamAssignmentNeed.where(team_id: team_ids).ordered_by_assignment_title.includes(:assignment)
        needs.group_by(&:team_id).each do |team_id, team_needs|
          data[team_id][:assignment_needs] = team_needs
        end
      when "clarity"
        owned = Document.for_organization(@organization).where(owner_type: "Team", owner_id: team_ids).unarchived
        owned.group_by(&:owner_id).each do |team_id, docs|
          data[team_id][:owned_clarity_count] = docs.size
        end
        linked_counts = DocumentLink.where(linkable_type: "Team", linkable_id: team_ids).group(:linkable_id).count
        linked_counts.each do |team_id, count|
          data[team_id][:linked_clarity_count] = count
        end
      when "maap"
        ObjectMaintainer.where(maintainer_type: "Team", maintainer_id: team_ids).group(:maintainer_id).count.each do |team_id, count|
          data[team_id][:maintained_count] = count
        end
      when "asana"
        TeamAsanaLink.where(team_id: team_ids).each do |link|
          data[link.team_id][:asana_url] = link.url
        end
      when "kudos"
        data.merge!(kudos_counts_for(teams))
      when "goals_lifecycle"
        summaries = GoalLifecycleSummary.call(
          teams: teams,
          viewer_person: @current_person
        )
        summaries.each do |team_id, summary|
          data[team_id] = summary
        end
      end

      data
    end

    def kudos_counts_for(teams)
      counts = teams.each_with_object({}) { |team, memo| memo[team.id] = { kudos_count: 0 } }
      return counts if @current_person.blank?

      member_ids_by_team = teams.each_with_object({}) do |team, memo|
        memo[team.id] = team.team_members.map(&:company_teammate_id)
      end
      teammate_ids = member_ids_by_team.values.flatten.uniq
      return counts if teammate_ids.empty?

      observations = ObservationVisibilityQuery.new(@current_person, @organization).visible_observations
        .where(deleted_at: nil)
        .kudos_observations
        .where("observed_at >= ?", 14.days.ago)
        .joins(:observees)
        .where(observees: { teammate_id: teammate_ids })
        .includes(:observees)
        .distinct

      observations.each do |observation|
        observee_ids = observation.observees.map(&:teammate_id)
        member_ids_by_team.each do |team_id, member_ids|
          counts[team_id][:kudos_count] += 1 if (observee_ids & member_ids).any?
        end
      end
      counts
    end

    def confidence_map_for(teams)
      return {} if teams.empty?

      goals_by_team_id = EngagementHealth::GoalConfidence
        .scorable_goals_for_owners(owner_type: "Team", owner_ids: teams.map(&:id))
        .group_by(&:owner_id)

      teams.each_with_object({}) do |team, memo|
        goals = Array(goals_by_team_id[team.id])
        rollup = EngagementHealth::GoalConfidence.rollup_status(goals)
        memo[team.id] = {
          goals: goals,
          status: rollup[:status],
          empty: goals.empty?,
          item_statuses: rollup[:item_statuses]
        }
      end
    end

    def spotlight_stats_for(teams, confidence_by_team_id)
      counts = {
        EngagementHealth::HEALTHY => 0,
        EngagementHealth::WARNING => 0,
        EngagementHealth::NEEDS_ATTENTION => 0
      }
      teams_without_goals = 0

      teams.each do |team|
        row = confidence_by_team_id[team.id] || { status: EngagementHealth::NEEDS_ATTENTION, empty: true }
        counts[row[:status]] += 1
        teams_without_goals += 1 if row[:empty]
      end

      total = teams.size
      {
        total_teams: total,
        healthy_count: counts[EngagementHealth::HEALTHY],
        warning_count: counts[EngagementHealth::WARNING],
        needs_attention_count: counts[EngagementHealth::NEEDS_ATTENTION],
        teams_without_goals: teams_without_goals,
        healthy_pct: percent(counts[EngagementHealth::HEALTHY], total)
      }
    end

    def percent(part, total)
      return 0 if total.zero?

      ((part.to_f / total) * 100).round
    end

    def view_style
      self.class.normalize(@params[:view], VIEW_STYLES, DEFAULT_VIEW_STYLE)
    end

    def sort
      self.class.normalize(@params[:sort], SORTS, DEFAULT_SORT)
    end

    def direction
      self.class.normalize(@params[:direction], DIRECTIONS, DEFAULT_DIRECTION)
    end

    def spotlight
      self.class.normalize(@params[:spotlight], SPOTLIGHTS, DEFAULT_SPOTLIGHT)
    end

    def team_type_filter
      @team_type_filter ||= TeamTypeFilter.from_params(@params)
    end

    def team_types
      team_type_filter.key
    end

    def member_of_me?
      @params[:member_of].to_s == "me"
    end
  end
end
