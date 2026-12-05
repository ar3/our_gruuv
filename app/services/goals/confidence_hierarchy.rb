# frozen_string_literal: true

module Goals
  # Confidence overview aggregates + confidence hierarchy tree rows for a filtered
  # goal set. Primary parent = lowest parent id among parents in the set.
  # Multi-parent children nest fully under the primary parent; non-primary parents
  # get a reference stub (no duplicated subtree) so the link is still visible.
  class ConfidenceHierarchy
    TOLERANCE = 5
    Agreement = Data.define(:state, :child_avg, :child_min, :child_max, :child_count, :own)

    DropRow = Data.define(:goal, :first_confidence, :latest_confidence, :delta)

    Aggregates = Data.define(
      :checked_count,
      :goal_count,
      :least_confident,
      :least_confident_tie_count,
      :least_confident_goals,
      :average_confidence,
      :biggest_drop,
      :biggest_drops,
      :track_counts,
      :age_buckets,
      :agreement_counts,
      :dots,
      :empty
    )

    TreeRow = Data.define(
      :goal,
      :depth,
      :leaf,
      :parent_count,
      :own_percentage,
      :arrow,
      :age_bucket,
      :age_label,
      :agreement,
      :first_check_in,
      :latest_check_in,
      :section_root,
      :descendants_count,
      :direct_children_count,
      :active_descendants_count,
      :active_direct_children_count,
      :reference,
      :shown_under
    )

    DisplayChild = Data.define(:goal, :reference)

    def initialize(goals:, as_of: Date.current, root_goal_ids: nil, sort: "most_likely_target_date", direction: "asc")
      @goals = goals.to_a
      @goals_by_id = @goals.index_by(&:id)
      @goal_ids = @goals_by_id.keys.to_set
      @as_of = as_of
      @forced_root_ids = Array(root_goal_ids).map(&:to_i).presence
      @sort = sort.presence || "most_likely_target_date"
      @direction = direction
      preload_links_and_check_ins!
    end

    def aggregates
      # Include roots: evidence is any check in the filtered set (flat or hierarchical).
      checked = @goals.select { |g| own(g) }

      least = checked.map { |g| own(g) }.min
      least_goals = least.nil? ? [] : checked.select { |g| own(g) == least }.sort_by { |g| g.title.to_s.downcase }
      least_tie = least_goals.size
      avg = mean(checked.map { |g| own(g) })

      drop_rows = checked.filter_map do |g|
        delta = confidence_delta(g)
        next unless delta&.negative?

        DropRow.new(
          goal: g,
          first_confidence: first_check_in(g)&.confidence_percentage,
          latest_confidence: own(g),
          delta: delta
        )
      end.sort_by { |row| [row.delta, row.goal.title.to_s.downcase] }
      biggest_drop = drop_rows.first&.delta

      age_buckets = { fresh: 0, aging: 0, stale: 0, never: 0 }
      checked.each do |g|
        age_buckets[ConfidenceAge.bucket(latest_check_in(g), as_of: @as_of)] += 1
      end

      track_counts = { no_check: 0, on_track: 0, off_track: 0, stale: 0 }
      @goals.each do |g|
        check = latest_check_in(g)
        if check.blank?
          track_counts[:no_check] += 1
          next
        end

        status = g.on_track_status_for_check_in(check, as_of: @as_of)
        case status
        when :stale
          track_counts[:stale] += 1
        when :red
          track_counts[:off_track] += 1
        when :good_green, :green, :yellow
          track_counts[:on_track] += 1
        else
          track_counts[:no_check] += 1
        end
      end

      agreement_counts = Hash.new(0)
      @goals.each { |g| agreement_counts[agreement(g).state] += 1 }

      Aggregates.new(
        checked_count: checked.size,
        goal_count: @goals.size,
        least_confident: least,
        least_confident_tie_count: least_tie,
        least_confident_goals: least_goals,
        average_confidence: avg,
        biggest_drop: biggest_drop,
        biggest_drops: drop_rows.first(3),
        track_counts: track_counts,
        age_buckets: age_buckets,
        agreement_counts: agreement_counts,
        dots: build_dots(checked),
        empty: checked.empty?
      )
    end

    def tree_rows
      rows = []
      root_goals.each do |root|
        rows << build_row(root, depth: 0, section_root: true)
        append_children_rows(rows, root, depth: 1)
      end
      rows
    end

    def root_goals
      if @forced_root_ids
        @forced_root_ids.filter_map { |id| @goals_by_id[id] }
      else
        sort_goals(@goals.select { |g| parents_in_set(g).empty? })
      end
    end

    def goal_for(id)
      @goals_by_id[id.to_i]
    end

    def own(goal)
      latest_check_in(goal)&.confidence_percentage
    end

    def latest_check_in(goal)
      @latest_by_goal[goal.id]
    end

    def first_check_in(goal)
      @first_by_goal[goal.id]
    end

    def confidence_delta(goal)
      first = first_check_in(goal)
      last = latest_check_in(goal)
      return nil unless first && last && first.id != last.id
      return nil if first.confidence_percentage.nil? || last.confidence_percentage.nil?

      last.confidence_percentage - first.confidence_percentage
    end

    def arrow(goal)
      delta = confidence_delta(goal)
      return :none if delta.nil?
      return :up if delta.positive?
      return :down if delta.negative?

      :flat
    end

    def checks_under(goal, seen = Set.new)
      results = []
      walk_descendants(goal, seen) do |child|
        results << child if own(child)
      end
      results
    end

    def child_values(goal)
      children_of(goal).filter_map do |child|
        own(child) || mean(checks_under(child).map { |c| own(c) })
      end
    end

    def agreement(goal)
      vals = child_values(goal)
      if vals.empty?
        return Agreement.new(state: :none, child_avg: nil, child_min: nil, child_max: nil, child_count: 0, own: own(goal))
      end

      avg = mean(vals)
      own_val = own(goal)
      if own_val.nil?
        return Agreement.new(
          state: :no_check,
          child_avg: avg,
          child_min: vals.min,
          child_max: vals.max,
          child_count: vals.size,
          own: nil
        )
      end

      diff = own_val - avg
      state =
        if diff.abs <= TOLERANCE
          :in_step
        elsif diff.negative?
          :should_be_higher
        else
          :should_be_lower
        end

      Agreement.new(
        state: state,
        child_avg: avg,
        child_min: vals.min,
        child_max: vals.max,
        child_count: vals.size,
        own: own_val
      )
    end

    def parents_in_set(goal)
      (@parents_by_child[goal.id] || []).filter_map { |id| @goals_by_id[id] }.sort_by(&:id)
    end

    def primary_parent(goal)
      parents_in_set(goal).first
    end

    # Primary placement only — used for agreement, descendant counts, and full nesting.
    def children_of(goal)
      sort_goals(
        linked_children_of(goal).select do |child|
          primary_parent(child)&.id == goal.id || parents_in_set(child).empty?
        end
      )
    end

    # Primary children plus reference stubs for multi-parent links under non-primary parents.
    def display_children_of(goal)
      entries = linked_children_of(goal).map do |child|
        primary = primary_parent(child)
        DisplayChild.new(goal: child, reference: primary.present? && primary.id != goal.id)
      end
      by_id = entries.index_by { |entry| entry.goal.id }
      sort_goals(entries.map(&:goal)).filter_map { |sorted| by_id[sorted.id] }
    end

    def row_for(goal, depth:, section_root: false, reference: false)
      build_row(goal, depth: depth, section_root: section_root, reference: reference)
    end

    private

    def sort_goals(goals)
      CollectionSorter.call(goals, sort: @sort, direction: @direction)
    end

    def linked_children_of(goal)
      (@children_by_parent[goal.id] || []).filter_map { |id| @goals_by_id[id] }
    end

    def active_goal?(goal)
      goal.started_at.present? && goal.completed_at.blank? && goal.deleted_at.blank?
    end

    def preload_links_and_check_ins!
      links = GoalLink.where(parent_id: @goal_ids).where(child_id: @goal_ids)
      @children_by_parent = Hash.new { |h, k| h[k] = [] }
      @parents_by_child = Hash.new { |h, k| h[k] = [] }
      links.each do |link|
        @children_by_parent[link.parent_id] << link.child_id
        @parents_by_child[link.child_id] << link.parent_id
      end

      check_ins = GoalCheckIn.where(goal_id: @goal_ids).includes(:confidence_reporter).order(:check_in_week_start, :id)
      grouped = check_ins.group_by(&:goal_id)
      @first_by_goal = {}
      @latest_by_goal = {}
      grouped.each do |goal_id, rows|
        @first_by_goal[goal_id] = rows.first
        @latest_by_goal[goal_id] = rows.last
      end
    end

    def walk_descendants(goal, seen, &block)
      children_of(goal).each do |child|
        next if seen.include?(child.id)

        seen.add(child.id)
        yield child
        walk_descendants(child, seen, &block)
      end
    end

    def mean(values)
      values = values.compact
      return nil if values.empty?

      values.sum.to_f / values.size
    end

    def build_dots(checked)
      checked.each_with_index.map do |goal, index|
        latest = latest_check_in(goal)
        first = first_check_in(goal)
        {
          goal_id: goal.id,
          title: goal.title,
          confidence: own(goal),
          age_bucket: ConfidenceAge.bucket(latest, as_of: @as_of),
          lane: index % 4,
          first_confidence: first&.confidence_percentage,
          delta: confidence_delta(goal)
        }
      end
    end

    def append_children_rows(rows, parent, depth:)
      display_children_of(parent).each do |entry|
        rows << build_row(entry.goal, depth: depth, section_root: false, reference: entry.reference)
        next if entry.reference

        append_children_rows(rows, entry.goal, depth: depth + 1)
      end
    end

    def build_row(goal, depth:, section_root:, reference: false)
      kids = children_of(goal)
      descendants_count = 0
      active_descendants = 0
      unless reference
        walk_descendants(goal, Set.new) do |descendant|
          descendants_count += 1
          active_descendants += 1 if active_goal?(descendant)
        end
      end

      TreeRow.new(
        goal: goal,
        depth: depth,
        leaf: reference || kids.empty?,
        parent_count: parents_in_set(goal).size,
        own_percentage: own(goal),
        arrow: arrow(goal),
        age_bucket: ConfidenceAge.bucket(latest_check_in(goal), as_of: @as_of),
        age_label: ConfidenceAge.age_label(latest_check_in(goal), as_of: @as_of),
        agreement: agreement(goal),
        first_check_in: first_check_in(goal),
        latest_check_in: latest_check_in(goal),
        section_root: section_root,
        descendants_count: reference ? 0 : descendants_count,
        direct_children_count: reference ? 0 : kids.size,
        active_descendants_count: reference ? 0 : active_descendants,
        active_direct_children_count: reference ? 0 : kids.count { |child| active_goal?(child) },
        reference: reference,
        shown_under: reference ? primary_parent(goal) : nil
      )
    end
  end
end
