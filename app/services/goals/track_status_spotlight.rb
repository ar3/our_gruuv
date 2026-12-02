# frozen_string_literal: true

module Goals
  # Spotlight counts for On-Track / Off-Track / Unclear (+ completed secondary row).
  # Uses the same stack as pills: Goal#on_track_status_for_check_in + ConfidenceAge + draft/completed.
  class TrackStatusSpotlight
    Result = Struct.new(
      :on_track,
      :off_track,
      :unclear,
      :stale,
      :draft,
      :never_checked,
      :hit,
      :hit_late,
      :missed,
      :completed_in_set,
      keyword_init: true
    )

    def initialize(goals:, as_of: Date.current)
      @goals = goals
      @as_of = as_of
    end

    def call
      goals = Array(@goals)
      latest_by_goal = latest_check_ins_for(goals)

      counts = {
        on_track: 0,
        off_track: 0,
        unclear: 0,
        stale: 0,
        draft: 0,
        never_checked: 0,
        hit: 0,
        hit_late: 0,
        missed: 0
      }

      goals.each do |goal|
        if goal.completed_at.present?
          classify_completed!(counts, goal, latest_by_goal[goal.id])
          next
        end

        if goal.started_at.nil?
          counts[:draft] += 1
          counts[:unclear] += 1
          next
        end

        check_in = latest_by_goal[goal.id]
        if check_in.blank?
          counts[:never_checked] += 1
          counts[:unclear] += 1
          next
        end

        status = goal.on_track_status_for_check_in(check_in, as_of: @as_of)
        case status
        when :good_green, :green, :yellow
          counts[:on_track] += 1
        when :red
          counts[:off_track] += 1
        when :stale
          counts[:stale] += 1
          counts[:unclear] += 1
        else
          # :na or unknown — started but track can't be computed (e.g. missing dates)
          counts[:never_checked] += 1
          counts[:unclear] += 1
        end
      end

      completed_in_set = counts[:hit] + counts[:hit_late] + counts[:missed]

      Result.new(
        on_track: counts[:on_track],
        off_track: counts[:off_track],
        unclear: counts[:unclear],
        stale: counts[:stale],
        draft: counts[:draft],
        never_checked: counts[:never_checked],
        hit: counts[:hit],
        hit_late: counts[:hit_late],
        missed: counts[:missed],
        completed_in_set: completed_in_set.positive?
      )
    end

    private

    def latest_check_ins_for(goals)
      ids = goals.map(&:id)
      return {} if ids.empty?

      GoalCheckIn
        .where(goal_id: ids)
        .recent
        .group_by(&:goal_id)
        .transform_values(&:first)
    end

    def classify_completed!(counts, goal, check_in)
      outcome = completion_outcome(goal, check_in)
      case outcome
      when :hit
        counts[:hit] += 1
      when :hit_late
        counts[:hit_late] += 1
      when :miss
        counts[:missed] += 1
      else
        # Completed without a clear Hit/Miss signal — count as Hit-style done
        counts[:hit] += 1
      end
    end

    def completion_outcome(goal, check_in)
      return nil unless check_in

      if check_in.confidence_percentage == 100
        if goal.most_likely_target_date.present? && goal.completed_at.present? &&
            goal.completed_at.to_date > goal.most_likely_target_date
          :hit_late
        else
          :hit
        end
      elsif check_in.confidence_percentage == 0
        :miss
      end
    end
  end
end
