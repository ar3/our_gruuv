# frozen_string_literal: true

class MilestonesQuery
  SORT_FIELDS = %w[attained_at person_name ability_name milestone_level].freeze
  DEFAULT_SORT_FIELD = "attained_at"
  DEFAULT_TIMEFRAME = "last_90_days"
  ATTAINED_FILTERS = %w[all me].freeze
  VIEW_STYLES = %w[table list wall_trophy wall_badge wall_confetti wall cards].freeze
  SPOTLIGHTS = %w[overview high_achievers level_5 recent none].freeze

  LEGACY_SORT_MAP = {
    "attained_at_desc" => %w[attained_at desc],
    "attained_at_asc" => %w[attained_at asc],
    "person_name_asc" => %w[person_name asc],
    "person_name_desc" => %w[person_name desc],
    "ability_name_asc" => %w[ability_name asc],
    "ability_name_desc" => %w[ability_name desc],
    "milestone_level_desc" => %w[milestone_level desc],
    "milestone_level_asc" => %w[milestone_level asc]
  }.freeze

  TIMEFRAMES = %w[
    all today this_week this_month last_30_days last_90_days this_year between
  ].freeze

  attr_reader :organization, :params, :current_person

  def initialize(organization, params = {}, current_person: nil)
    @organization = organization
    @params = params
    @current_person = current_person
  end

  def call
    milestones = base_scope
    milestones = filter_by_published(milestones)
    milestones = filter_by_timeframe(milestones)
    milestones = filter_by_ability(milestones)
    milestones = filter_by_milestone_level(milestones)
    milestones = filter_by_person(milestones)
    milestones = filter_by_attained(milestones)
    milestones = apply_sort(milestones)
    milestones
  end

  def current_filters
    filters = {}
    filters[:privacy] = params[:privacy] if params[:privacy].present?
    if params[:timeframe].present?
      filters[:timeframe] = params[:timeframe]
    elsif current_timeframe != "all"
      filters[:timeframe] = current_timeframe
    end
    if current_timeframe == "between"
      filters[:timeframe_start_date] = params[:timeframe_start_date] if params[:timeframe_start_date].present?
      filters[:timeframe_end_date] = params[:timeframe_end_date] if params[:timeframe_end_date].present?
    end
    filters[:ability] = params[:ability] if params[:ability].present?
    filters[:milestone_level] = params[:milestone_level] if params[:milestone_level].present?
    filters[:person] = params[:person] if params[:person].present?
    filters[:attained] = current_attained if current_attained != "all"
    filters
  end

  def current_attained
    value = params[:attained].to_s
    ATTAINED_FILTERS.include?(value) ? value : "all"
  end

  def current_timeframe
    value = params[:timeframe].to_s
    return DEFAULT_TIMEFRAME if value.blank?
    return value if TIMEFRAMES.include?(value)

    DEFAULT_TIMEFRAME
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
    return params[:view] if params[:view].present?
    return params[:viewStyle] if params[:viewStyle].present?

    "wall_badge"
  end

  def current_spotlight
    value = params[:spotlight].to_s
    SPOTLIGHTS.include?(value) ? value : "overview"
  end

  def has_active_filters?
    current_filters.any?
  end

  private

  def base_scope
    TeammateMilestone.joins(:ability, :company_teammate, :certifying_teammate)
                     .where(abilities: { company_id: @organization.id })
                     .includes(:ability, :company_teammate, certifying_teammate: :person)
  end

  def filter_by_published(milestones)
    case params[:privacy]
    when "published"
      milestones.published
    when "private"
      milestones.unpublished
    else
      # Default: only show published milestones on celebration page
      milestones.published
    end
  end

  def filter_by_timeframe(milestones)
    case current_timeframe
    when "today"
      milestones.where(attained_at: Date.current)
    when "this_week"
      milestones.where(attained_at: 1.week.ago..Time.current)
    when "this_month"
      milestones.where(attained_at: 1.month.ago..Time.current)
    when "last_30_days"
      milestones.where(attained_at: 30.days.ago..Time.current)
    when "last_90_days"
      milestones.where(attained_at: 90.days.ago..Time.current)
    when "this_year"
      milestones.where(attained_at: Date.current.beginning_of_year..Time.current)
    when "between"
      start_date = params[:timeframe_start_date].present? ? Date.parse(params[:timeframe_start_date]) : nil
      end_date = params[:timeframe_end_date].present? ? Date.parse(params[:timeframe_end_date]) : nil
      if start_date && end_date
        milestones.where(attained_at: start_date..end_date)
      else
        milestones
      end
    else
      milestones
    end
  end

  def filter_by_ability(milestones)
    return milestones unless params[:ability].present?

    milestones.where(abilities: { id: params[:ability] })
  end

  def filter_by_milestone_level(milestones)
    return milestones unless params[:milestone_level].present?

    milestones.where(milestone_level: params[:milestone_level])
  end

  def filter_by_person(milestones)
    return milestones unless params[:person].present?

    milestones.joins(company_teammate: :person).where(people: { id: params[:person] })
  end

  def filter_by_attained(milestones)
    return milestones unless current_attained == "me"
    return milestones.none if current_person.blank?

    teammate_ids = CompanyTeammate.where(organization: organization, person_id: current_person.id).select(:id)
    milestones.where(teammate_id: teammate_ids)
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
    when "attained_at", "milestone_level" then "desc"
    else "asc"
    end
  end

  def apply_sort(milestones)
    field = current_sort_field
    descending = current_direction == "desc"
    dir_sql = descending ? "DESC" : "ASC"

    case field
    when "attained_at"
      milestones.order(attained_at: descending ? :desc : :asc)
    when "person_name"
      milestones.joins(company_teammate: :person)
                .order(Arel.sql("people.last_name #{dir_sql}, people.first_name #{dir_sql}"))
    when "ability_name"
      milestones.joins(:ability).order(Arel.sql("abilities.name #{dir_sql}"))
    when "milestone_level"
      milestones.order(milestone_level: descending ? :desc : :asc, attained_at: :desc)
    else
      milestones.order(attained_at: :desc)
    end
  end
end
