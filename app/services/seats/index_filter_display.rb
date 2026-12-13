# frozen_string_literal: true

module Seats
  # Turns Seats List query params into grey spotlight-footer pills.
  class IndexFilterDisplay
    NON_FILTER_KEYS = %w[
      view sort direction spotlight page controller action organization_id id
      return_url return_text utf8 authenticity_token commit _method preset
    ].freeze

    STATE_LABELS = {
      "draft" => "Draft",
      "being_considered" => "Being Considered",
      "open" => "Open / unfilled",
      "filled" => "Open / filled",
      "closed" => "Closed",
      "archived" => "Archived"
    }.freeze

    HAS_DIRECT_REPORTS_LABELS = {
      "true" => "Has direct reports",
      "false" => "No direct reports"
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
      result.concat(state_pills)
      result.concat(has_direct_reports_pills)

      leftover = @params.keys.map(&:to_s) - NON_FILTER_KEYS - %w[state has_direct_reports]
      leftover.each do |key|
        value = @params[key]
        next if value.blank?

        Array(value).each do |entry|
          next if entry.blank?

          result << Pill.new(key: "#{key}:#{entry}", label: "#{key.humanize}: #{entry}")
        end
      end

      result.presence || [Pill.new(key: "all", label: "All")]
    end

    private

    def state_pills
      raw = @params[:state]
      return [] if raw.blank?

      Array(raw).map(&:to_s).reject(&:blank?).map do |state|
        Pill.new(key: "state:#{state}", label: STATE_LABELS.fetch(state, state.humanize))
      end
    end

    def has_direct_reports_pills
      value = @params[:has_direct_reports].to_s
      return [] if value.blank? || value == "all"

      [Pill.new(key: "has_direct_reports", label: HAS_DIRECT_REPORTS_LABELS.fetch(value, value.humanize))]
    end
  end
end
