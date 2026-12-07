# frozen_string_literal: true

module Teams
  # Turns Teams List query params into grey spotlight-footer pills.
  class IndexFilterDisplay
    NON_FILTER_KEYS = %w[
      view sort direction spotlight page controller action organization_id id
      return_url return_text utf8 authenticity_token commit _method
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
      if @params[:team_types].to_s == "all"
        result << Pill.new(key: "team_types", label: "All team types")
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
