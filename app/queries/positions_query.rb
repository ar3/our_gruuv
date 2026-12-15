# frozen_string_literal: true

class PositionsQuery
  SORT_FIELDS = %w[name level assignments created_at].freeze
  DEFAULT_SORT_FIELD = "name"
  VIEW_STYLES = %w[table quick_view].freeze
  DEFAULT_VIEW_STYLE = "table"
  SPOTLIGHTS = %w[high_assignment_count recently_created none].freeze
  TITLES_POSITION_COUNTS = %w[exactly_3 less_than_3].freeze
  HAS_ASSIGNMENTS_VALUES = %w[with without].freeze

  LEGACY_SORT_MAP = {
    "created_at_asc" => %w[created_at asc]
  }.freeze

  RECENT_WINDOW_DAYS = 90
  TOP_SPOTLIGHT_ROWS = 5

  attr_reader :organization, :params

  def initialize(organization, params = {})
    @organization = organization
    @params = params
  end

  def positions
    apply_sort(filtered_positions_scope)
  end

  def titles_for_index
    @titles_for_index ||= begin
      titles = titles_scope.to_a
      titles = filter_titles_by_position_count(titles)
      titles.each { |title| apply_positions_to_title!(title) }
      titles.reject! { |title| title.positions.empty? && position_filters_active? }
      sort_titles!(titles)
      titles
    end
  end

  def current_filters
    filters = {}
    filters[:department] = params[:department] if params[:department].present?
    filters[:title] = params[:title] if params[:title].present?
    filters[:position_level] = params[:position_level] if params[:position_level].present?
    filters[:major_version] = params[:major_version] if params[:major_version].present?
    filters[:titles_position_count] = current_titles_position_count if current_titles_position_count != "all"
    filters[:has_assignments] = current_has_assignments if current_has_assignments != "all"
    filters[:show_archived] = "1" if show_archived?
    filters
  end

  def current_sort_field
    sort_field_and_direction.first
  end

  def current_direction
    sort_field_and_direction.last
  end

  def current_sort
    current_sort_field
  end

  def current_view
    value = params[:view].to_s
    return value if VIEW_STYLES.include?(value)

    DEFAULT_VIEW_STYLE
  end

  def current_spotlight
    value = params[:spotlight].to_s
    return value if SPOTLIGHTS.include?(value)

    "none"
  end

  def current_titles_position_count
    value = params[:titles_position_count].to_s
    return value if TITLES_POSITION_COUNTS.include?(value)

    "all"
  end

  def current_has_assignments
    value = params[:has_assignments].to_s
    return value if HAS_ASSIGNMENTS_VALUES.include?(value)

    "all"
  end

  def show_archived?
    params[:show_archived].to_s == "1"
  end

  def has_active_filters?
    current_filters.any?
  end

  def spotlight_stats
    case current_spotlight
    when "high_assignment_count"
      high_assignment_count_stats
    when "recently_created"
      recently_created_stats
    else
      {}
    end
  end

  private

  def titles_scope
    scope = organization.titles
    scope = scope.unarchived unless show_archived?
    scope = scope.where(id: params[:title]) if params[:title].present?
    scope = scope.where(department_id: params[:department]) if params[:department].present?
    scope.includes(
      :department,
      position_major_level: :position_levels,
      positions: [:position_level]
    ).order(:external_title)
  end

  def filtered_positions_scope
    scope = organization.positions
    scope = scope.unarchived unless show_archived?
    scope = scope.where(title_id: params[:title]) if params[:title].present?
    scope = scope.where(position_level_id: params[:position_level]) if params[:position_level].present?
    if params[:department].present?
      scope = scope.joins(:title).where(titles: { department_id: params[:department] })
    end
    if params[:major_version].present?
      major_version = params[:major_version].to_i
      scope = scope.where("semantic_version LIKE ?", "#{major_version}.%")
    end
    scope = filter_scope_by_assignments(scope)
    scope.includes(:title, :position_level)
  end

  def filter_scope_by_assignments(scope)
    case current_has_assignments
    when "with"
      scope.where(id: PositionAssignment.select(:position_id))
    when "without"
      scope.where.not(id: PositionAssignment.select(:position_id))
    else
      scope
    end
  end

  def filter_titles_by_position_count(titles)
    case current_titles_position_count
    when "exactly_3"
      titles.select { |title| visible_positions_for(title).size == 3 }
    when "less_than_3"
      titles.select { |title| visible_positions_for(title).size < 3 }
    else
      titles
    end
  end

  def visible_positions_for(title)
    positions = title.positions.to_a
    show_archived? ? positions : positions.reject(&:archived?)
  end

  def apply_positions_to_title!(title)
    positions = visible_positions_for(title)
    positions = positions.select { |position| position.position_level_id.to_s == params[:position_level].to_s } if params[:position_level].present?
    if params[:major_version].present?
      major_version = params[:major_version].to_i
      positions = positions.select { |position| position.semantic_version.to_s.start_with?("#{major_version}.") }
    end
    case current_has_assignments
    when "with"
      positions = positions.select { |position| assignment_counts[position.id].to_i.positive? }
    when "without"
      positions = positions.select { |position| assignment_counts[position.id].to_i.zero? }
    end
    title.association(:positions).target = sort_positions_array(positions)
  end

  def position_filters_active?
    params[:position_level].present? ||
      params[:major_version].present? ||
      current_has_assignments != "all"
  end

  def sort_titles!(titles)
    descending = current_direction == "desc"
    case current_sort_field
    when "name"
      titles.sort_by! { |title| title.external_title.to_s.downcase }
      titles.reverse! if descending
    when "created_at"
      titles.sort_by! { |title| title.positions.map(&:created_at).compact.max || Time.at(0) }
      titles.reverse! if descending
    when "assignments"
      titles.sort_by! { |title| title.positions.sum { |position| assignment_counts[position.id].to_i } }
      titles.reverse! if descending
    when "level"
      # Positions within each title are sorted; keep title name order.
      titles.sort_by! { |title| title.external_title.to_s.downcase }
    end
  end

  def sort_positions_array(positions)
    descending = current_direction == "desc"
    sorted =
      case current_sort_field
      when "level"
        positions.sort_by { |position| position.position_level&.level.to_s }
      when "assignments"
        positions.sort_by { |position| assignment_counts[position.id].to_i }
      when "created_at"
        positions.sort_by { |position| position.created_at || Time.at(0) }
      else
        positions.sort_by { |position| position.position_level&.level.to_s }
      end
    descending ? sorted.reverse : sorted
  end

  def apply_sort(scope)
    field = current_sort_field
    descending = current_direction == "desc"
    dir_sql = descending ? "DESC" : "ASC"

    case field
    when "name"
      scope.joins(:title).order(Arel.sql("titles.external_title #{dir_sql}"))
    when "level"
      scope.left_joins(:position_level).order(Arel.sql("position_levels.level #{dir_sql}"))
    when "assignments"
      scope.left_joins(:position_assignments)
           .group("positions.id")
           .order(Arel.sql("COUNT(position_assignments.id) #{dir_sql}"))
    when "created_at"
      scope.order(created_at: descending ? :desc : :asc)
    else
      scope.ordered
    end
  end

  def sort_field_and_direction
    @sort_field_and_direction ||= begin
      raw = params[:sort].to_s
      if LEGACY_SORT_MAP.key?(raw)
        LEGACY_SORT_MAP[raw]
      else
        field = SORT_FIELDS.include?(raw) ? raw : DEFAULT_SORT_FIELD
        direction = params[:direction].to_s
        direction = default_direction_for(field) unless %w[asc desc].include?(direction)
        [field, direction]
      end
    end
  end

  def default_direction_for(field)
    case field
    when "created_at", "assignments" then "desc"
    else "asc"
    end
  end

  def assignment_counts
    @assignment_counts ||= PositionAssignment.where(position_id: organization.positions.select(:id))
                                             .group(:position_id)
                                             .count
  end

  def high_assignment_count_stats
    positions = spotlight_position_pool
    counts = positions.map { |position| [position, assignment_counts[position.id].to_i] }
    with_assignments = counts.count { |_position, count| count.positive? }
    total_assignments = counts.sum { |_position, count| count }
    top = counts.sort_by { |_position, count| -count }.first(TOP_SPOTLIGHT_ROWS)

    {
      total_positions: positions.size,
      with_assignments: with_assignments,
      without_assignments: positions.size - with_assignments,
      max_assignment_count: counts.map(&:last).max || 0,
      average_assignment_count: positions.empty? ? 0.0 : (total_assignments.to_f / positions.size).round(1),
      top_positions: top.map { |position, count| { position: position, count: count } }
    }
  end

  def recently_created_stats
    positions = spotlight_position_pool.sort_by { |position| position.created_at || Time.at(0) }.reverse
    now = Time.current
    {
      total_positions: positions.size,
      created_last_30_days: positions.count { |position| position.created_at && position.created_at >= 30.days.ago(now) },
      created_last_90_days: positions.count { |position| position.created_at && position.created_at >= RECENT_WINDOW_DAYS.days.ago(now) },
      recent_positions: positions.first(TOP_SPOTLIGHT_ROWS).map { |position| { position: position, created_at: position.created_at } }
    }
  end

  def spotlight_position_pool
    titles_for_index.flat_map(&:positions)
  end
end
