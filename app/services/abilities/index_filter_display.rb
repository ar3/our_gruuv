# frozen_string_literal: true

module Abilities
  # Turns Abilities List query params into grey spotlight-footer pills.
  class IndexFilterDisplay
    NON_FILTER_KEYS = %w[
      view sort direction spotlight page controller action organization_id id
      return_url return_text utf8 authenticity_token commit _method
    ].freeze

    ATTAINED_LABELS = {
      "me" => "Abilities I've attained"
    }.freeze

    REQUIRED_FOR_LABELS = {
      "current" => "Required for current position",
      "current_and_future" => "Required for current and future position"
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
      result.concat(name_pills)
      result.concat(department_pills)
      result.concat(attained_pills)
      result.concat(required_for_pills)
      result.concat(milestone_status_pills)
      if @params[:major_version].present?
        result << Pill.new(key: "major_version", label: "v#{@params[:major_version]}.x.x")
      end
      if @params[:show_archived].to_s == "1"
        result << Pill.new(key: "show_archived", label: "Including archived")
      end

      leftover = @params.keys.map(&:to_s) - NON_FILTER_KEYS -
                 %w[name department_id attained required_for milestone_status major_version show_archived]
      leftover.each do |key|
        value = @params[key]
        next if value.blank?

        result << Pill.new(key: key, label: "#{key.humanize}: #{value}")
      end

      result.presence || [Pill.new(key: "all", label: "All")]
    end

    private

    def name_pills
      return [] if @params[:name].blank?

      [Pill.new(key: "name", label: "Name: #{@params[:name]}")]
    end

    def attained_pills
      value = @params[:attained].to_s
      return [] if value.blank? || value == "all"

      [Pill.new(key: "attained", label: ATTAINED_LABELS.fetch(value, value.humanize))]
    end

    def required_for_pills
      value = @params[:required_for].to_s
      return [] if value.blank? || value == "all"

      [Pill.new(key: "required_for", label: REQUIRED_FOR_LABELS.fetch(value, value.humanize))]
    end

    def milestone_status_pills
      statuses = Array(@params[:milestone_status]).map(&:to_s).reject(&:blank?)
      return [] if statuses.empty?

      statuses.map do |status|
        Pill.new(key: "milestone_status:#{status}", label: "Milestones: #{status.humanize}")
      end
    end

    def department_pills
      raw = @params[:department_id]
      return [] if raw.blank?

      if raw.to_s == "none"
        root = @organization.root_company || @organization
        return [Pill.new(key: "department_id:none", label: "#{root.display_name} (No Department)")]
      end

      department = Department.find_by(id: raw)
      [
        Pill.new(
          key: "department_id",
          label: department&.display_name.presence || "Department #{raw}"
        )
      ]
    end
  end
end
