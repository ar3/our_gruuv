# frozen_string_literal: true

module Employees
  class AbilityCoverageService
    Result = Struct.new(
      :ability,
      :min_milestone_level,
      :level_counts,
      :total_holders,
      :gap_summary,
      :top_required_level,
      :single_holder_warning,
      :recent_90_days_count,
      :most_recent_attained_at,
      :row_data_by_teammate_id,
      :recently_awarded_abilities,
      :most_awarded_abilities,
      keyword_init: true
    )

    RowData = Struct.new(
      :milestone,
      :required_level,
      :status,
      :manager,
      keyword_init: true
    )

    def self.call(organization:, ability:, filtered_teammates:, paginated_teammates:, min_milestone_level: 1)
      new(
        organization: organization,
        ability: ability,
        filtered_teammates: filtered_teammates,
        paginated_teammates: paginated_teammates,
        min_milestone_level: min_milestone_level
      ).call
    end

    def initialize(organization:, ability:, filtered_teammates:, paginated_teammates:, min_milestone_level: 1)
      @organization = organization
      @ability = ability
      @filtered_teammates = filtered_teammates
      @paginated_teammates = paginated_teammates
      @min_milestone_level = min_milestone_level.to_i.between?(1, 5) ? min_milestone_level.to_i : 1
    end

    def call
      return build_empty_state_result if @ability.nil?

      org_ids = organization_hierarchy_ids
      all_active_holders = load_highest_milestones_for_ability(org_ids)
      level_counts = { 5 => 0, 4 => 0, 3 => 0, 2 => 0, 1 => 0 }
      all_active_holders.each_value { |m| level_counts[m.milestone_level] += 1 if level_counts.key?(m.milestone_level) }

      filtered_ids = extract_teammate_ids(@filtered_teammates)
      required_levels = load_required_levels_for_teammates(filtered_ids, org_ids)

      meets = 0
      below = 0
      not_required = 0
      filtered_ids.each do |tid|
        milestone = all_active_holders[tid]
        req = required_levels[tid]
        if req.nil?
          not_required += 1
        elsif milestone && milestone.milestone_level >= req
          meets += 1
        else
          below += 1
        end
      end

      top_required_level = compute_top_required_level
      top_level_holders_count =
        if top_required_level
          all_active_holders.values.count { |m| m.milestone_level >= top_required_level }
        else
          0
        end

      cutoff = 90.days.ago.to_date
      recent_90_days_count = all_active_holders.values.count { |m| m.attained_at && m.attained_at >= cutoff }
      most_recent_attained_at = all_active_holders.values.filter_map(&:attained_at).max

      paginated_ids = extract_teammate_ids(@paginated_teammates)
      managers_by_teammate_id = load_managers_for_teammates(paginated_ids, org_ids)

      row_data = {}
      paginated_ids.each do |tid|
        milestone = all_active_holders[tid]
        req = required_levels[tid]
        status =
          if req.nil?
            :not_required
          elsif milestone && milestone.milestone_level >= req
            :meets
          else
            :below
          end
        row_data[tid] = RowData.new(
          milestone: milestone,
          required_level: req,
          status: status,
          manager: managers_by_teammate_id[tid]
        )
      end

      Result.new(
        ability: @ability,
        min_milestone_level: @min_milestone_level,
        level_counts: level_counts,
        total_holders: all_active_holders.size,
        gap_summary: {
          meets: meets,
          below: below,
          not_required: not_required,
          required_total: meets + below
        },
        top_required_level: top_required_level,
        single_holder_warning: top_required_level.present? && top_level_holders_count == 1,
        recent_90_days_count: recent_90_days_count,
        most_recent_attained_at: most_recent_attained_at,
        row_data_by_teammate_id: row_data,
        recently_awarded_abilities: [],
        most_awarded_abilities: []
      )
    end

    private

    def build_empty_state_result
      org_ids = organization_hierarchy_ids
      active_milestones = TeammateMilestone
        .joins(:ability, :company_teammate)
        .where(abilities: { company_id: @organization.id, deleted_at: nil })
        .where(teammates: { organization_id: org_ids })
        .where.not(teammates: { first_employed_at: nil })
        .where(teammates: { last_terminated_at: nil })

      recent_rows = active_milestones
        .group("abilities.id")
        .order(Arel.sql("MAX(teammate_milestones.attained_at) DESC"))
        .limit(3)
        .pluck(Arel.sql("abilities.id, MAX(teammate_milestones.attained_at), COUNT(DISTINCT teammate_milestones.teammate_id)"))

      most_rows = active_milestones
        .group("abilities.id")
        .order(Arel.sql("COUNT(DISTINCT teammate_milestones.teammate_id) DESC, MAX(teammate_milestones.attained_at) DESC"))
        .limit(3)
        .pluck(Arel.sql("abilities.id, COUNT(DISTINCT teammate_milestones.teammate_id), MAX(teammate_milestones.attained_at)"))

      ability_ids = (recent_rows.map(&:first) + most_rows.map(&:first)).uniq
      abilities_by_id = Ability.where(id: ability_ids).index_by(&:id)

      recently_awarded = recent_rows.filter_map do |aid, last_attained, holder_count|
        ability = abilities_by_id[aid]
        next unless ability

        { ability: ability, last_attained_at: last_attained, holder_count: holder_count }
      end

      most_awarded = most_rows.filter_map do |aid, holder_count, last_attained|
        ability = abilities_by_id[aid]
        next unless ability

        { ability: ability, holder_count: holder_count, last_attained_at: last_attained }
      end

      Result.new(
        ability: nil,
        min_milestone_level: @min_milestone_level,
        level_counts: {},
        total_holders: 0,
        gap_summary: {},
        top_required_level: nil,
        single_holder_warning: false,
        recent_90_days_count: 0,
        most_recent_attained_at: nil,
        row_data_by_teammate_id: {},
        recently_awarded_abilities: recently_awarded,
        most_awarded_abilities: most_awarded
      )
    end

    def organization_hierarchy_ids
      @organization.company? ? @organization.self_and_descendants.map(&:id) : [@organization.id]
    end

    def extract_teammate_ids(teammates)
      return [] if teammates.blank?

      teammates.is_a?(Array) ? teammates.map(&:id) : teammates.pluck(:id)
    end

    def load_highest_milestones_for_ability(org_ids)
      milestones = @ability.teammate_milestones
        .joins(:company_teammate)
        .where(teammates: { organization_id: org_ids })
        .where.not(teammates: { first_employed_at: nil })
        .where(teammates: { last_terminated_at: nil })
        .to_a

      milestones.group_by(&:teammate_id).transform_values do |records|
        records.max_by { |r| [r.milestone_level, r.attained_at || Date.new(1900, 1, 1)] }
      end
    end

    def load_required_levels_for_teammates(teammate_ids, org_ids)
      return {} if teammate_ids.empty?

      required = {}

      position_reqs = PositionAbility.where(ability_id: @ability.id).pluck(:position_id, :milestone_level).to_h
      if position_reqs.any?
        EmploymentTenure.active
          .where(teammate_id: teammate_ids, company_id: org_ids, position_id: position_reqs.keys)
          .pluck(:teammate_id, :position_id)
          .each do |tid, pid|
            lvl = position_reqs[pid]
            required[tid] = [required[tid], lvl].compact.max
          end
      end

      assignment_reqs = AssignmentAbility.where(ability_id: @ability.id).pluck(:assignment_id, :milestone_level).to_h
      if assignment_reqs.any?
        AssignmentTenure.active
          .where(teammate_id: teammate_ids, assignment_id: assignment_reqs.keys)
          .pluck(:teammate_id, :assignment_id)
          .each do |tid, aid|
            lvl = assignment_reqs[aid]
            required[tid] = [required[tid], lvl].compact.max
          end
      end

      required
    end

    def compute_top_required_level
      [
        PositionAbility.where(ability_id: @ability.id).maximum(:milestone_level),
        AssignmentAbility.where(ability_id: @ability.id).maximum(:milestone_level)
      ].compact.max
    end

    def load_managers_for_teammates(teammate_ids, org_ids)
      return {} if teammate_ids.empty?

      EmploymentTenure.active
        .where(teammate_id: teammate_ids, company_id: org_ids)
        .includes(manager_teammate: :person)
        .each_with_object({}) do |tenure, map|
          map[tenure.teammate_id] ||= tenure.manager_teammate
        end
    end
  end
end
