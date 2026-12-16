# frozen_string_literal: true

module Teams
  # Turns Teams List query params into grey spotlight-footer pills.
  class IndexFilterDisplay
    NON_FILTER_KEYS = %w[
      view sort direction spotlight page controller action organization_id id
      return_url return_text utf8 authenticity_token commit _method team
    ].freeze

    Pill = Struct.new(:key, :label, keyword_init: true)

    def self.pills(params:)
      new(params: params).pills
    end

    def initialize(params:)
      @params = params.respond_to?(:to_unsafe_h) ? params.to_unsafe_h : params.to_h
      @params = @params.with_indifferent_access
    end

    def pills
      result = []
      result << Pill.new(key: "member_of", label: "Just my teams") if @params[:member_of].to_s == "me"

      filter = TeamTypeFilter.from_params(@params)
      unless filter.default?
        if filter.key == "custom"
          filter.types.each do |type|
            result << Pill.new(key: "team_types", label: Team::TEAM_TYPE_LABELS[type] || type.humanize)
          end
        else
          result << Pill.new(key: "team_types", label: filter.label)
        end
      end

      leftover = @params.keys.map(&:to_s) - NON_FILTER_KEYS - %w[member_of team_types]
      leftover.each do |key|
        value = @params[key]
        next if value.blank?

        result << Pill.new(key: key, label: "#{key.humanize}: #{value}")
      end

      result
    end
  end
end
