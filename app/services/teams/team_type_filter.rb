# frozen_string_literal: true

module Teams
  # Parses Teams List / Health type filters from query params or Customize View checkboxes.
  class TeamTypeFilter
    OPERATING_TYPES = %w[long_lived short_lived].freeze
    ADMINISTRATIVE_TYPES = %w[library_co_owners maap_maintainers].freeze
    TYPES = (OPERATING_TYPES + ADMINISTRATIVE_TYPES).freeze

    PRESETS = {
      "operating" => OPERATING_TYPES,
      "long_lived" => %w[long_lived],
      "short_lived" => %w[short_lived],
      "library_co_owners" => %w[library_co_owners],
      "maap_maintainers" => %w[maap_maintainers],
      "administrative" => ADMINISTRATIVE_TYPES,
      "all" => TYPES
    }.freeze

    PRESET_LABELS = {
      "operating" => "Long-lived and short-lived",
      "long_lived" => "Long-lived only",
      "short_lived" => "Short-lived only",
      "library_co_owners" => "Library co-owners only",
      "maap_maintainers" => "MAAP Maintainers only",
      "administrative" => "Administrative only",
      "all" => "All team types",
      "custom" => "Custom team types"
    }.freeze

    DROPDOWN_OPTIONS = PRESETS.keys.map { |key| [ PRESET_LABELS[key], key ] }.freeze
    DEFAULT_KEY = "operating"
    LEGACY_DEFAULT_KEYS = %w[general].freeze

    attr_reader :key, :types

    def self.from_params(params)
      raw = extract_raw(params)
      if checkbox_param?(raw)
        from_checkbox_values(Array(raw))
      else
        from_preset(raw)
      end
    end

    def self.from_customize_params(params)
      from_checkbox_values(Array(extract_raw(params)))
    end

    def self.from_preset(value)
      key = value.to_s
      key = DEFAULT_KEY if key.blank? || LEGACY_DEFAULT_KEYS.include?(key)
      types = PRESETS[key]
      return new(DEFAULT_KEY, PRESETS[DEFAULT_KEY]) if types.nil?

      new(key, types)
    end

    def self.from_checkbox_values(values)
      types = normalize_types(values)
      return new("all", TYPES) if types.empty? || types.sort == TYPES.sort

      preset = PRESETS.find { |_key, preset_types| preset_types.sort == types.sort }&.first
      new(preset || "custom", types)
    end

    def self.extract_raw(params)
      hash = params.respond_to?(:to_unsafe_h) ? params.to_unsafe_h : params.to_h
      hash = hash.with_indifferent_access
      hash[:team_types]
    end
    private_class_method :extract_raw

    def self.checkbox_param?(raw)
      raw.is_a?(Array) || raw.is_a?(ActionController::Parameters)
    end
    private_class_method :checkbox_param?

    def self.normalize_types(values)
      Array(values).map(&:to_s).select { |type| TYPES.include?(type) }.uniq
    end
    private_class_method :normalize_types

    def initialize(key, types)
      @key = key.to_s
      @types = Array(types).map(&:to_s)
    end

    def label
      PRESET_LABELS[key] || PRESET_LABELS["custom"]
    end

    def default?
      key == DEFAULT_KEY
    end

    def all?
      key == "all"
    end

    def mixed?
      types.size > 1
    end

    def query_param
      return if default?
      return types if key == "custom"

      key
    end

    def checkbox_selected?(type)
      types.include?(type.to_s)
    end
  end
end
