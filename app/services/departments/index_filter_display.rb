# frozen_string_literal: true

module Departments
  class IndexFilterDisplay
    NON_FILTER_KEYS = %w[
      view sort direction spotlight page controller action organization_id id
      return_url return_text utf8 authenticity_token commit _method department
    ].freeze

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
      if @params[:name].present?
        result << Pill.new(key: "name", label: "Name: #{@params[:name]}")
      end
      if @params[:show_archived].to_s == "1"
        result << Pill.new(key: "show_archived", label: "Including archived")
      end

      leftover = @params.keys.map(&:to_s) - NON_FILTER_KEYS - %w[name show_archived]
      leftover.each do |key|
        value = @params[key]
        next if value.blank?

        result << Pill.new(key: key, label: "#{key.humanize}: #{value}")
      end

      result.presence || [Pill.new(key: "all", label: "All")]
    end
  end
end
