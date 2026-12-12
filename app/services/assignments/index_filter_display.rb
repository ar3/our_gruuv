# frozen_string_literal: true

module Assignments
  # Turns Assignments List query params into grey spotlight-footer pills.
  class IndexFilterDisplay
    NON_FILTER_KEYS = %w[
      view sort direction spotlight page controller action organization_id id
      return_url return_text utf8 authenticity_token commit _method
    ].freeze

    MEMBERSHIP_LABELS = {
      "current" => "My current assignments",
      "possible" => "My possible assignments"
    }.freeze

    WITH_WITHOUT_LABELS = {
      "with" => "W/",
      "without" => "W/o"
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
      result.concat(department_pills)
      result.concat(membership_pills)
      result.concat(with_without_pills(:outcomes_filter, "Outcomes"))
      result.concat(with_without_pills(:abilities_filter, "Abilities"))
      result.concat(with_without_pills(:connections_filter, "Connections"))
      if @params[:major_version].present?
        result << Pill.new(key: "major_version", label: "v#{@params[:major_version]}.x.x")
      end
      if @params[:show_archived].to_s == "1"
        result << Pill.new(key: "show_archived", label: "Including archived")
      end

      leftover = @params.keys.map(&:to_s) - NON_FILTER_KEYS -
                 %w[departments membership outcomes_filter abilities_filter connections_filter major_version show_archived]
      leftover.each do |key|
        value = @params[key]
        next if value.blank?

        result << Pill.new(key: key, label: "#{key.humanize}: #{value}")
      end

      result.presence || [Pill.new(key: "all", label: "All")]
    end

    private

    def membership_pills
      membership = @params[:membership].to_s
      return [] if membership.blank? || membership == "all"

      [Pill.new(key: "membership", label: MEMBERSHIP_LABELS.fetch(membership, membership.humanize))]
    end

    def with_without_pills(key, prefix)
      value = @params[key].to_s
      return [] if value.blank? || value == "all"

      suffix = WITH_WITHOUT_LABELS.fetch(value, value.humanize)
      [Pill.new(key: key.to_s, label: "#{prefix}: #{suffix}")]
    end

    def department_pills
      raw = @params[:departments]
      return [] if raw.blank?

      department_params =
        case raw
        when Array then raw.map(&:to_s).map(&:strip).reject(&:blank?)
        else raw.to_s.split(",").map(&:strip).reject(&:blank?)
        end
      return [] if department_params.empty?

      has_none = department_params.include?("none") || department_params.include?("")
      department_ids = department_params.reject { |p| p == "none" || p == "" }.map(&:to_i).reject(&:zero?)
      departments = department_ids.any? ? Department.where(id: department_ids).index_by(&:id) : {}

      pills = []
      if has_none
        root = @organization.root_company || @organization
        pills << Pill.new(key: "departments:none", label: "#{root.display_name} (No Department)")
      end
      department_ids.each do |id|
        dept = departments[id]
        pills << Pill.new(key: "departments:#{id}", label: dept&.display_name.presence || "Department #{id}")
      end
      pills
    end
  end
end
