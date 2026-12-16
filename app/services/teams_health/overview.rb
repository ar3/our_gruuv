# frozen_string_literal: true

module TeamsHealth
  # Live org-level Teams Health. Each team is scored on Team-owned Goal
  # Confidence and Team-owned Clarity document freshness. Overall status is
  # the worse of those two indicators. No owned docs is Healthy.
  class Overview
    TEAM_TYPE_FILTERS = Teams::TeamTypeFilter::PRESETS.keys.freeze
    DEFAULT_TEAM_TYPES = Teams::TeamTypeFilter::DEFAULT_KEY

    Row = Struct.new(
      :team,
      :overall_status,
      :goal_status,
      :goal_count,
      :goals_empty,
      :doc_status,
      :doc_count,
      keyword_init: true
    )

    Result = Struct.new(
      :team_types,
      :team_type_filter,
      :rows,
      :teams_by_department,
      :total_teams,
      :healthy_count,
      :warning_count,
      :needs_attention_count,
      :healthy_pct,
      :needs_attention_pct,
      keyword_init: true
    )

    def self.normalize_team_types(value)
      Teams::TeamTypeFilter.from_params(team_types: value).key
    end

    def initialize(organization:, team_types: nil, params: nil, reference_time: Time.current)
      @organization = organization
      @team_type_filter = if params
        Teams::TeamTypeFilter.from_params(params)
      else
        Teams::TeamTypeFilter.from_params(team_types: team_types)
      end
      @team_types = @team_type_filter.key
      @reference_time = reference_time
    end

    def call
      teams = load_teams
      rows = build_rows(teams)
      counts = status_counts(rows)
      total = rows.size

      Result.new(
        team_types: @team_types,
        team_type_filter: @team_type_filter,
        rows: rows,
        teams_by_department: group_by_department(rows),
        total_teams: total,
        healthy_count: counts[EngagementHealth::HEALTHY],
        warning_count: counts[EngagementHealth::WARNING],
        needs_attention_count: counts[EngagementHealth::NEEDS_ATTENTION],
        healthy_pct: percent(counts[EngagementHealth::HEALTHY], total),
        needs_attention_pct: percent(counts[EngagementHealth::NEEDS_ATTENTION], total)
      )
    end

    private

    def load_teams
      Team.for_company(@organization).active.includes(:department)
        .where(team_type: @team_type_filter.types)
        .ordered.to_a
    end

    def build_rows(teams)
      return [] if teams.empty?

      team_ids = teams.map(&:id)
      goals_by_team_id = EngagementHealth::GoalConfidence
        .scorable_goals_for_owners(
          owner_type: "Team",
          owner_ids: team_ids,
          reference_time: @reference_time
        )
        .group_by(&:owner_id)

      docs_by_team_id = Document.for_organization(@organization)
        .unarchived
        .where(owner_type: "Team", owner_id: team_ids)
        .includes(:document_reactions)
        .group_by(&:owner_id)

      teams.map do |team|
        goals = Array(goals_by_team_id[team.id])
        goal_rollup = EngagementHealth::GoalConfidence.rollup_status(
          goals,
          reference_time: @reference_time
        )
        docs = Array(docs_by_team_id[team.id])
        doc_status = document_status_for(docs)
        goal_status = goal_rollup[:status]

        Row.new(
          team: team,
          overall_status: EngagementHealth.worst_status([goal_status, doc_status]),
          goal_status: goal_status,
          goal_count: goals.size,
          goals_empty: goals.empty?,
          doc_status: doc_status,
          doc_count: docs.size
        )
      end
    end

    def document_status_for(docs)
      return EngagementHealth::HEALTHY if docs.blank?

      statuses = docs.map { |document| freshness_status_for(document) }
      EngagementHealth.worst_status(statuses)
    end

    def freshness_status_for(document)
      reactions = document.document_reactions
        .select { |reaction| reaction.created_at <= @reference_time }
        .sort_by { |reaction| [-reaction.created_at.to_f, -reaction.id] }
        .first(3)

      ClarityLibrary::FreshnessStatus.call(
        document,
        as_of: @reference_time,
        reactions: reactions
      ).status
    end

    def group_by_department(rows)
      grouped = rows.group_by { |row| row.team.department }
      grouped.sort_by { |dept, _| dept ? [1, dept.display_name.to_s.downcase] : [0, ""] }.to_h
    end

    def status_counts(rows)
      counts = {
        EngagementHealth::HEALTHY => 0,
        EngagementHealth::WARNING => 0,
        EngagementHealth::NEEDS_ATTENTION => 0
      }
      rows.each { |row| counts[row.overall_status] += 1 }
      counts
    end

    def percent(part, total)
      return 0 if total.zero?

      ((part.to_f / total) * 100).round
    end
  end
end
