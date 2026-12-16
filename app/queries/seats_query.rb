# frozen_string_literal: true

class SeatsQuery
  SORT_FIELDS = %w[seat_needed_by title state created_at].freeze
  DEFAULT_SORT_FIELD = "seat_needed_by"
  VIEW_STYLES = %w[table table_with_employee seat_maap_health seat_hierarchy quick_view].freeze
  DEFAULT_VIEW_STYLE = "table"
  SPOTLIGHTS = %w[coverage_overview none].freeze

  # Combined keys that are not also valid SORT_FIELDS.
  LEGACY_SORT_MAP = {
    "seat_needed_by_desc" => %w[seat_needed_by desc],
    "title_desc" => %w[title desc],
    "created_at_asc" => %w[created_at asc]
  }.freeze

  attr_reader :organization, :params

  def initialize(organization, params = {})
    @organization = organization
    @params = params
  end

  def call
    seats = base_scope
    seats = filter_by_state(seats)
    seats = filter_by_has_direct_reports(seats)
    seats = apply_sort(seats)
    seats.distinct
  end

  def current_filters
    filters = {}
    filters[:state] = Array(params[:state]) if params[:state].present?
    filters[:has_direct_reports] = params[:has_direct_reports] if params[:has_direct_reports].present?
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

    "coverage_overview"
  end

  def current_has_direct_reports
    value = params[:has_direct_reports].to_s
    return value if %w[true false].include?(value)

    "all"
  end

  def has_active_filters?
    current_filters.any?
  end

  private

  def base_scope
    Seat.for_organization(organization)
        .includes(:title, :titles, :reports_to_seat, :reporting_seats, employment_tenures: { company_teammate: :person })
  end

  def filter_by_state(seats)
    return seats unless params[:state].present?

    states = Array(params[:state])
    return seats if states.empty?

    seats.where(state: states)
  end

  def filter_by_has_direct_reports(seats)
    return seats unless params[:has_direct_reports].present?

    case params[:has_direct_reports].to_s
    when "true"
      seats.where(id: Seat.select(:reports_to_seat_id).where.not(reports_to_seat_id: nil))
    when "false"
      seats.where.not(id: Seat.select(:reports_to_seat_id).where.not(reports_to_seat_id: nil))
    else
      seats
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
    when "created_at" then "desc"
    else "asc"
    end
  end

  def apply_sort(seats)
    field = current_sort_field
    descending = current_direction == "desc"
    dir_sql = descending ? "DESC" : "ASC"

    case field
    when "title"
      seats.joins(:title).order(
        Arel.sql("titles.external_title #{dir_sql}, seats.seat_needed_by ASC")
      )
    when "seat_needed_by"
      seats.order(seat_needed_by: descending ? :desc : :asc)
    when "state"
      seats.order(Arel.sql("seats.state #{dir_sql}, seats.seat_needed_by ASC"))
    when "created_at"
      seats.order(created_at: descending ? :desc : :asc)
    else
      seats.order(seat_needed_by: :asc)
    end
  end
end
