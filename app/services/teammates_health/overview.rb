# frozen_string_literal: true

module TeammatesHealth
  # People Engagement Health signals rolled up by department (plus No department).
  # Distinct from Departments Health (object Expectation Alignment).
  # Includes every employed teammate in the org.
  class Overview
    CategoryStats = Struct.new(
      :category,
      :label,
      :teammate_count,
      :scored_count,
      :healthy_count,
      :warning_count,
      :needs_attention_count,
      :missing_count,
      :healthy_pct,
      keyword_init: true
    )

    DepartmentRow = Struct.new(
      :department,
      :label,
      :teammate_count,
      :categories,
      keyword_init: true
    )

    Result = Struct.new(
      :department_rows,
      :teammate_count,
      :department_count,
      keyword_init: true
    )

    def self.call(organization:)
      new(organization: organization).call
    end

    def initialize(organization:)
      @organization = organization
    end

    def call
      rows = build_rows
      Result.new(
        department_rows: rows,
        teammate_count: teammate_ids.size,
        department_count: rows.count { |row| row.department.present? }
      )
    end

    private

    attr_reader :organization

    def build_rows
      buckets = department_buckets
      department_ids = buckets.keys.compact
      departments_by_id = Department.where(id: department_ids).index_by(&:id)

      ordered_keys = departments_by_id.values.sort_by { |d| d.name.to_s.downcase }.map(&:id)
      ordered_keys << nil if buckets.key?(nil)

      ordered_keys.filter_map do |key|
        ids = buckets[key] || []
        next if ids.empty?

        department = key.present? ? departments_by_id[key] : nil
        DepartmentRow.new(
          department: department,
          label: department&.name.presence || "No department",
          teammate_count: ids.size,
          categories: category_stats_for(ids)
        )
      end
    end

    # Direct department via active employment → position → title.
    # Employed teammates with no department (or no tenure/title) land in No department.
    def department_buckets
      buckets = Hash.new { |h, k| h[k] = [] }
      assigned = {}

      membership_pairs.each do |teammate_id, department_id|
        next unless department_id.present?
        next if assigned[teammate_id]

        buckets[department_id] << teammate_id unless buckets[department_id].include?(teammate_id)
        assigned[teammate_id] = true
      end

      teammate_ids.each do |teammate_id|
        next if assigned[teammate_id]

        buckets[nil] << teammate_id
      end
      buckets
    end

    def membership_pairs
      @membership_pairs ||= CompanyTeammate.employed
                                           .where(organization: organization)
                                           .joins(employment_tenures: { position: :title })
                                           .where(employment_tenures: { ended_at: nil })
                                           .pluck("teammates.id", "titles.department_id")
    end

    def teammate_ids
      @teammate_ids ||= CompanyTeammate.employed.where(organization: organization).pluck(:id)
    end

    def rollups_by_teammate
      @rollups_by_teammate ||= begin
        rows = EngagementHealthStatus.category_rollups
                                     .where(organization: organization, teammate_id: teammate_ids)
                                     .pluck(:teammate_id, :category, :status)
        map = Hash.new { |h, tid| h[tid] = {} }
        rows.each { |tid, category, status| map[tid][category] = status }
        map
      end
    end

    def category_stats_for(ids)
      EngagementHealth::CATEGORIES.map do |category|
        counts = EngagementHealth::STATUSES.index_with(0)
        scored = 0
        ids.each do |tid|
          status = rollups_by_teammate.dig(tid, category)
          next if status.blank?

          scored += 1
          counts[status] += 1 if counts.key?(status)
        end
        missing = ids.size - scored
        healthy = counts[EngagementHealth::HEALTHY]
        CategoryStats.new(
          category: category,
          label: EngagementHealth::CATEGORY_LABELS.fetch(category),
          teammate_count: ids.size,
          scored_count: scored,
          healthy_count: healthy,
          warning_count: counts[EngagementHealth::WARNING],
          needs_attention_count: counts[EngagementHealth::NEEDS_ATTENTION],
          missing_count: missing,
          healthy_pct: ids.empty? ? 0 : ((healthy.to_f / ids.size) * 100).round
        )
      end
    end
  end
end
