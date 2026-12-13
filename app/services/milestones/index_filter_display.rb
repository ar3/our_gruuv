# frozen_string_literal: true

module Milestones
  # Turns Celebrate Milestones query params into grey spotlight-footer pills.
  class IndexFilterDisplay
    NON_FILTER_KEYS = %w[
      view sort direction spotlight page controller action organization_id id
      return_url return_text utf8 authenticity_token commit _method viewStyle
    ].freeze

    ATTAINED_LABELS = {
      "me" => "My milestones"
    }.freeze

    TIMEFRAME_LABELS = {
      "all" => "All time",
      "today" => "Today",
      "this_week" => "This week",
      "this_month" => "This month",
      "last_30_days" => "Last 30 days",
      "last_90_days" => "Last 90 days",
      "this_year" => "This year",
      "between" => "Custom dates"
    }.freeze

    PRIVACY_LABELS = {
      "published" => "Published to company",
      "private" => "Private"
    }.freeze

    Pill = Struct.new(:key, :label, keyword_init: true)

    def self.pills(organization:, params:)
      new(organization: organization, params: params).pills
    end

    def initialize(organization:, params:)
      @organization = organization
      @params = params.respond_to?(:to_unsafe_h) ? params.to_unsafe_h : params.to_h
      @params = @params.with_indifferent_access
    end

    def pills
      result = []
      result.concat(attained_pills)
      result.concat(timeframe_pills)
      result.concat(ability_pills)
      result.concat(milestone_level_pills)
      result.concat(person_pills)
      result.concat(privacy_pills)

      leftover = @params.keys.map(&:to_s) - NON_FILTER_KEYS -
                 %w[attained timeframe timeframe_start_date timeframe_end_date ability milestone_level person privacy]
      leftover.each do |key|
        value = @params[key]
        next if value.blank?

        result << Pill.new(key: key, label: "#{key.humanize}: #{value}")
      end

      result.presence || [Pill.new(key: "all", label: "All")]
    end

    private

    def attained_pills
      value = @params[:attained].to_s
      return [] if value.blank? || value == "all"

      [Pill.new(key: "attained", label: ATTAINED_LABELS.fetch(value, value.humanize))]
    end

    def timeframe_pills
      value = @params[:timeframe].to_s
      return [] if value.blank?

      if value == "between"
        start_date = @params[:timeframe_start_date]
        end_date = @params[:timeframe_end_date]
        label =
          if start_date.present? && end_date.present?
            "#{start_date} – #{end_date}"
          else
            TIMEFRAME_LABELS["between"]
          end
        return [Pill.new(key: "timeframe", label: label)]
      end

      [Pill.new(key: "timeframe", label: TIMEFRAME_LABELS.fetch(value, value.humanize))]
    end

    def ability_pills
      raw = @params[:ability]
      return [] if raw.blank?

      ability = Ability.find_by(id: raw)
      [Pill.new(key: "ability", label: ability&.name.presence || "Ability #{raw}")]
    end

    def milestone_level_pills
      raw = @params[:milestone_level]
      return [] if raw.blank?

      [Pill.new(key: "milestone_level", label: "Level #{raw}")]
    end

    def person_pills
      raw = @params[:person]
      return [] if raw.blank?

      person = Person.find_by(id: raw)
      [Pill.new(key: "person", label: person&.display_name.presence || "Person #{raw}")]
    end

    def privacy_pills
      value = @params[:privacy].to_s
      return [] if value.blank?

      [Pill.new(key: "privacy", label: PRIVACY_LABELS.fetch(value, value.humanize))]
    end
  end
end
