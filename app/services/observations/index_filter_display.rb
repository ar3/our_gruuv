# frozen_string_literal: true

module Observations
  class IndexFilterDisplay
    PRIVACY_LABELS = {
      "observer_only" => "Journal Entries",
      "observed_only" => "1-on-1 Feedback",
      "managers_only" => "Managers Only",
      "observed_and_managers" => "Full Transparency",
      "public_to_company" => "Public to Company",
      "public_to_world" => "Public to World"
    }.freeze

    TIMEFRAME_LABELS = {
      "this_week" => "This Week",
      "this_month" => "This Month",
      "this_quarter" => "This Quarter",
      "last_45_days" => "Last 45 Days",
      "last_90_days" => "Last 90 Days",
      "this_year" => "This Year",
      "between" => "Between dates",
      "all" => "All Time"
    }.freeze

    TYPE_LABELS = {
      "kudos" => "Kudos",
      "feedback" => "Feedback",
      "quick_note" => "Quick Note",
      "generic" => "Generic"
    }.freeze

    Pill = Struct.new(:key, :label, keyword_init: true)

    def self.pills(organization:, current_filters:, involving_teammates: nil, observer_teammate: nil, observee_teammate: nil)
      new(
        organization: organization,
        current_filters: current_filters,
        involving_teammates: involving_teammates,
        observer_teammate: observer_teammate,
        observee_teammate: observee_teammate
      ).pills
    end

    def initialize(organization:, current_filters:, involving_teammates:, observer_teammate:, observee_teammate:)
      @organization = organization
      @filters = (current_filters || {}).with_indifferent_access
      @involving_teammates = involving_teammates
      @observer_teammate = observer_teammate
      @observee_teammate = observee_teammate
    end

    def pills
      result = []
      result.concat(involving_pills)
      result.concat(observee_pills)
      result.concat(observer_pills)
      result.concat(privacy_pills)
      result.concat(draft_pills)
      result.concat(timeframe_pills)
      result.concat(type_pills)
      result.concat(archived_pills)
      result.concat(goal_pills)
      result.concat(rateable_pills)
      result
    end

    private

    def involving_pills
      Array(@involving_teammates).filter_map do |teammate|
        name = teammate.person&.casual_name
        next if name.blank?

        Pill.new(key: "involving:#{teammate.id}", label: "Observations involving #{name}")
      end
    end

    def observee_pills
      return [] unless @observee_teammate

      name = @observee_teammate.person&.casual_name
      return [] if name.blank?

      [Pill.new(key: "observee", label: "Observations about #{name}")]
    end

    def observer_pills
      return [] unless @observer_teammate

      name = @observer_teammate.person&.casual_name
      return [] if name.blank?

      [Pill.new(key: "observer", label: "Observations by #{name}")]
    end

    def privacy_pills
      Array(@filters[:privacy]).map(&:to_s).reject(&:blank?).map do |level|
        Pill.new(key: "privacy:#{level}", label: PRIVACY_LABELS[level] || level.humanize)
      end
    end

    def draft_pills
      case @filters[:draft].to_s
      when "true"
        [Pill.new(key: "draft", label: "Only Drafts")]
      when "false"
        [Pill.new(key: "draft", label: "Only Published")]
      else
        []
      end
    end

    def timeframe_pills
      timeframe = @filters[:timeframe].to_s
      return [] if timeframe.blank? || timeframe == "all"

      label = TIMEFRAME_LABELS[timeframe] || timeframe.humanize
      if timeframe == "between"
        start_date = @filters[:timeframe_start_date]
        end_date = @filters[:timeframe_end_date]
        label = "Between #{start_date} and #{end_date}" if start_date.present? && end_date.present?
      end
      [Pill.new(key: "timeframe", label: label)]
    end

    def type_pills
      type = @filters[:observation_type].to_s
      return [] if type.blank?

      [Pill.new(key: "observation_type", label: TYPE_LABELS[type] || type.humanize)]
    end

    def archived_pills
      value = @filters[:include_soft_deleted]
      return [] unless value.present? && (value == true || value.to_s == "true")

      [Pill.new(key: "include_soft_deleted", label: "Show archived observations")]
    end

    def goal_pills
      goal_id = @filters[:goal_id].to_s.presence
      return [] unless goal_id

      goal = @organization.respond_to?(:goals) ? @organization.goals.find_by(id: goal_id) : nil
      title = goal&.title.presence || "Selected goal"
      [Pill.new(key: "goal", label: "Goal: #{title}")]
    end

    def rateable_pills
      type = @filters[:rateable_type].to_s.presence
      id = @filters[:rateable_id].presence
      return [] unless type && id

      record = type.safe_constantize&.find_by(id: id)
      name = record.try(:title) || record.try(:name) || type
      [Pill.new(key: "rateable", label: "#{type}: #{name}")]
    end
  end
end
