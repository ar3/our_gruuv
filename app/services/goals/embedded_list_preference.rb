# frozen_string_literal: true

module Goals
  # Resolves and persists per-viewer goals list view/spotlight preferences for
  # embedded surfaces (team show, department show, goal showcase) and the
  # personal "all goal lists" default.
  class EmbeddedListPreference
    DEFAULT_VIEW = "confidence_hierarchy"
    DEFAULT_SPOTLIGHT = "confidence_overview"
    ALL_LISTS_VIEW_KEY = "goals_list_default_view"
    ALL_LISTS_SPOTLIGHT_KEY = "goals_list_default_spotlight"
    SURFACES = %w[team department showcase].freeze

    Resolved = Data.define(:view, :spotlight, :source, :object_view, :object_spotlight, :all_view, :all_spotlight) do
      def url_override?
        source == :url
      end

      def matches_all_lists?
        view.to_s == all_view.to_s && spotlight.to_s == all_spotlight.to_s
      end

      def matches_object?
        object_view.present? &&
          view.to_s == object_view.to_s &&
          spotlight.to_s == object_spotlight.to_s
      end
    end

    def initialize(person:, view_valid: nil, spotlight_valid: nil)
      @person = person
      @prefs = UserPreference.for_person(person)
      @view_valid = view_valid || ->(v) { GoalsHelper::GOAL_INDEX_VIEW_STYLES.include?(v.to_s) }
      @spotlight_valid = spotlight_valid || ->(s) {
        GoalsHelper::GOAL_INDEX_SPOTLIGHT_OPTIONS.any? { |_label, value| value == s.to_s }
      }
    end

    def resolve(surface:, object:, view_param: nil, spotlight_param: nil)
      surface = normalize_surface!(surface)
      all_view, all_spotlight = all_lists_defaults
      object_view = normalize_view(@prefs.preference(object_view_key(surface, object)))
      object_spotlight = normalize_spotlight(@prefs.preference(object_spotlight_key(surface, object)))

      url_view = normalize_view(view_param)
      url_spotlight = normalize_spotlight(spotlight_param)

      if url_view.present? || url_spotlight.present?
        view = url_view.presence || object_view.presence || all_view
        spotlight = url_spotlight.presence || object_spotlight.presence || all_spotlight
        source = :url
      elsif object_view.present? || object_spotlight.present?
        view = object_view.presence || all_view
        spotlight = object_spotlight.presence || all_spotlight
        source = :object
      else
        view = all_view
        spotlight = all_spotlight
        source = system_or_all_source(all_view, all_spotlight)
      end

      build_resolved(
        view: view,
        spotlight: spotlight,
        source: source,
        object_view: object_view,
        object_spotlight: object_spotlight,
        all_view: all_view,
        all_spotlight: all_spotlight
      )
    end

    # Goals index: no per-object preference — URL override, else all-lists default.
    def resolve_index(view_param: nil, spotlight_param: nil)
      all_view, all_spotlight = all_lists_defaults
      url_view = normalize_view(view_param)
      url_spotlight = normalize_spotlight(spotlight_param)

      if url_view.present? || url_spotlight.present?
        view = url_view.presence || all_view
        spotlight = url_spotlight.presence || all_spotlight
        source = :url
      else
        view = all_view
        spotlight = all_spotlight
        source = system_or_all_source(all_view, all_spotlight)
      end

      build_resolved(
        view: view,
        spotlight: spotlight,
        source: source,
        object_view: nil,
        object_spotlight: nil,
        all_view: all_view,
        all_spotlight: all_spotlight
      )
    end

    def save_object!(surface:, object:, view:, spotlight:)
      surface = normalize_surface!(surface)
      @prefs.update_preference(object_view_key(surface, object), normalize_view(view) || DEFAULT_VIEW)
      @prefs.update_preference(object_spotlight_key(surface, object), normalize_spotlight(spotlight) || DEFAULT_SPOTLIGHT)
    end

    def save_all_lists!(view:, spotlight:)
      @prefs.update_preference(ALL_LISTS_VIEW_KEY, normalize_view(view) || DEFAULT_VIEW)
      @prefs.update_preference(ALL_LISTS_SPOTLIGHT_KEY, normalize_spotlight(spotlight) || DEFAULT_SPOTLIGHT)
    end

    def object_view_key(surface, object)
      "goals_list_view_#{surface}_#{object.id}"
    end

    def object_spotlight_key(surface, object)
      "goals_list_spotlight_#{surface}_#{object.id}"
    end

    private

    def all_lists_defaults
      all_view = normalize_view(@prefs.preference(ALL_LISTS_VIEW_KEY)) || DEFAULT_VIEW
      all_spotlight = normalize_spotlight(@prefs.preference(ALL_LISTS_SPOTLIGHT_KEY)) || DEFAULT_SPOTLIGHT
      [all_view, all_spotlight]
    end

    def system_or_all_source(all_view, all_spotlight)
      all_view == DEFAULT_VIEW && all_spotlight == DEFAULT_SPOTLIGHT ? :system : :all
    end

    def build_resolved(view:, spotlight:, source:, object_view:, object_spotlight:, all_view:, all_spotlight:)
      Resolved.new(
        view: view,
        spotlight: spotlight,
        source: source,
        object_view: object_view,
        object_spotlight: object_spotlight,
        all_view: all_view,
        all_spotlight: all_spotlight
      )
    end

    def normalize_surface!(surface)
      key = surface.to_s
      raise ArgumentError, "unknown surface #{surface}" unless SURFACES.include?(key)

      key
    end

    def normalize_view(value)
      return nil if value.blank?

      value = value.to_s
      @view_valid.call(value) ? value : nil
    end

    def normalize_spotlight(value)
      return nil if value.blank?

      value = value.to_s
      @spotlight_valid.call(value) ? value : nil
    end
  end
end
