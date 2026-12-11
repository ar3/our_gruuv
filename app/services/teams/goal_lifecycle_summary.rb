# frozen_string_literal: true

module Teams
  # Past / Present / Future Team-owned goal scan for the Teams List lifecycle view.
  # Counts include only non-archived goals the viewer can already open.
  class GoalLifecycleSummary
    PAST_WINDOW_DAYS = EngagementHealth::Thresholds::COMPLETED_GOAL_WINDOW_DAYS
    CONFIDENCE_KEYS = %i[commit stretch transform unset].freeze
    CONFIDENCE_LABELS = {
      commit: "Commit",
      stretch: "Stretch",
      transform: "Transform",
      unset: "Unset"
    }.freeze

    def self.call(...)
      new(...).call
    end

    def initialize(teams:, viewer_person:, reference_time: Time.current)
      @teams = Array(teams)
      @viewer_person = viewer_person
      @reference_time = reference_time
      @today = reference_time.to_date
    end

    def call
      return {} if @teams.empty?

      goals_by_team_id = load_visible_goals.group_by(&:owner_id)
      @teams.each_with_object({}) do |team, memo|
        memo[team.id] = summarize(Array(goals_by_team_id[team.id]))
      end
    end

    private

    def load_visible_goals
      return [] if @viewer_person.blank?

      Goal.where(owner_type: "Team", owner_id: @teams.map(&:id), deleted_at: nil)
        .includes(:goal_check_ins, creator: :person)
        .select { |goal| goal.can_be_viewed_by?(@viewer_person) }
    end

    def summarize(goals)
      {
        past: past_summary(goals),
        present: present_summary(goals),
        future: future_summary(goals)
      }
    end

    def past_summary(goals)
      window_start = @reference_time - PAST_WINDOW_DAYS.days
      completed = goals.select do |goal|
        goal.completed_at.present? &&
          goal.completed_at >= window_start &&
          goal.completed_at <= @reference_time
      end

      buckets = CONFIDENCE_KEYS.index_with { empty_past_bucket(_1) }
      completed.each do |goal|
        key = past_confidence_key(goal)
        bucket = buckets[key]
        bucket[:count] += 1
        bucket[completion_outcome(goal)] += 1
      end

      groups = CONFIDENCE_KEYS.filter_map do |key|
        bucket = buckets[key]
        next if key == :unset && bucket[:count].zero?

        bucket
      end

      { groups: groups, count: completed.size }
    end

    def empty_past_bucket(key)
      {
        key: key,
        label: CONFIDENCE_LABELS[key],
        count: 0,
        hit: 0,
        hit_late: 0,
        miss: 0,
        done: 0
      }
    end

    def past_confidence_key(goal)
      value = goal.initial_confidence.to_s
      return value.to_sym if %w[commit stretch transform].include?(value)

      :unset
    end

    def completion_outcome(goal)
      check_in = latest_check_in(goal)
      return :done unless check_in&.confidence_percentage

      if check_in.confidence_percentage.to_i == 100
        if goal.most_likely_target_date.present? && goal.completed_at.to_date > goal.most_likely_target_date
          :hit_late
        else
          :hit
        end
      elsif check_in.confidence_percentage.to_i.zero?
        :miss
      else
        :done
      end
    end

    def present_summary(goals)
      present = goals.select { |goal| present_goal?(goal) }
      latest_values = present.filter_map { |goal| latest_check_in(goal)&.confidence_percentage }
      mix = { on_track: 0, off_track: 0, stale: 0, no_check: 0 }

      present.each do |goal|
        mix[present_track_bucket(goal)] += 1
      end

      {
        count: present.size,
        average_confidence: average_confidence(latest_values),
        mix: mix
      }
    end

    def present_goal?(goal)
      goal.completed_at.nil? &&
        goal.started_at.present? &&
        goal.started_at.to_date <= @today
    end

    def present_track_bucket(goal)
      check_in = latest_check_in(goal)
      return :no_check if check_in.blank?

      case goal.on_track_status_for_check_in(check_in, as_of: @today)
      when :good_green, :green, :yellow then :on_track
      when :red then :off_track
      when :stale then :stale
      else :no_check
      end
    end

    def average_confidence(values)
      return nil if values.empty?

      (values.sum.to_f / values.size).round
    end

    def future_summary(goals)
      drafts = goals.select { |goal| goal.completed_at.nil? && goal.started_at.nil? }
      scheduled = goals.select do |goal|
        goal.completed_at.nil? &&
          goal.started_at.present? &&
          goal.started_at.to_date > @today
      end

      {
        draft_count: drafts.size,
        scheduled_count: scheduled.size,
        next_start_on: scheduled.map { |goal| goal.started_at.to_date }.min
      }
    end

    def latest_check_in(goal)
      goal.goal_check_ins.max_by(&:check_in_week_start)
    end
  end
end
