# frozen_string_literal: true

module Positions
  # Turns Positions List query params into grey spotlight-footer pills.
  class IndexFilterDisplay
    NON_FILTER_KEYS = %w[
      view sort direction spotlight page controller action organization_id id
      return_url return_text utf8 authenticity_token commit _method preset
    ].freeze

    TITLES_POSITION_COUNT_LABELS = {
      "exactly_3" => "Titles with 3 positions",
      "less_than_3" => "Titles with less than 3 positions"
    }.freeze

    HAS_ASSIGNMENTS_LABELS = {
      "with" => "Positions with Assignments",
      "without" => "Positions w/o Assignments"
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
      result.concat(title_pills)
      result.concat(position_level_pills)
      result.concat(major_version_pills)
      result.concat(titles_position_count_pills)
      result.concat(has_assignments_pills)
      result.concat(show_archived_pills)

      leftover = @params.keys.map(&:to_s) - NON_FILTER_KEYS -
                 %w[department title position_level major_version titles_position_count has_assignments show_archived]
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

    def department_pills
      raw = @params[:department]
      return [] if raw.blank?

      ids = Array(raw).map(&:to_i).reject(&:zero?)
      return [] if ids.empty?

      departments = Department.where(id: ids).index_by(&:id)
      ids.map do |id|
        dept = departments[id]
        Pill.new(key: "department:#{id}", label: dept&.display_name.presence || "Department #{id}")
      end
    end

    def title_pills
      raw = @params[:title]
      return [] if raw.blank?

      ids = Array(raw).map(&:to_i).reject(&:zero?)
      return [] if ids.empty?

      titles = Title.where(id: ids).index_by(&:id)
      ids.map do |id|
        title = titles[id]
        Pill.new(key: "title:#{id}", label: title&.external_title.presence || "Title #{id}")
      end
    end

    def position_level_pills
      raw = @params[:position_level]
      return [] if raw.blank?

      ids = Array(raw).map(&:to_i).reject(&:zero?)
      return [] if ids.empty?

      levels = PositionLevel.where(id: ids).index_by(&:id)
      ids.map do |id|
        level = levels[id]
        Pill.new(key: "position_level:#{id}", label: level ? "Level #{level.level}" : "Level #{id}")
      end
    end

    def major_version_pills
      raw = @params[:major_version]
      return [] if raw.blank?

      Array(raw).map(&:to_s).reject(&:blank?).map do |version|
        Pill.new(key: "major_version:#{version}", label: "v#{version}.x.x")
      end
    end

    def titles_position_count_pills
      value = @params[:titles_position_count].to_s
      return [] if value.blank? || value == "all"

      [Pill.new(
        key: "titles_position_count:#{value}",
        label: TITLES_POSITION_COUNT_LABELS.fetch(value, value.humanize)
      )]
    end

    def has_assignments_pills
      value = @params[:has_assignments].to_s
      return [] if value.blank? || value == "all"

      [Pill.new(
        key: "has_assignments:#{value}",
        label: HAS_ASSIGNMENTS_LABELS.fetch(value, value.humanize)
      )]
    end

    def show_archived_pills
      return [] unless @params[:show_archived].to_s == "1"

      [Pill.new(key: "show_archived", label: "Including archived")]
    end
  end
end
