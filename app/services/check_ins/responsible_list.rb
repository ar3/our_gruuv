# frozen_string_literal: true

module CheckIns
  # Required Clarity items the viewer is responsible for:
  # own items as employee, plus direct-report items as manager.
  class ResponsibleList
    HEALTH_FILTERS = %w[needs_work all healthy warning needs_attention].freeze
    TYPE_FILTERS = %w[aspiration assignment position].freeze
    DEFAULT_HEALTH = "needs_work"
    NEEDS_WORK_STATUSES = [EngagementHealth::WARNING, EngagementHealth::NEEDS_ATTENTION].freeze

    def self.call(organization:, viewer_teammate:, viewer_person:, health: nil, teammate_id: nil, kind: nil)
      new(
        organization: organization,
        viewer_teammate: viewer_teammate,
        viewer_person: viewer_person,
        health: health,
        teammate_id: teammate_id,
        kind: kind
      ).call
    end

    def initialize(organization:, viewer_teammate:, viewer_person:, health: nil, teammate_id: nil, kind: nil)
      @organization = organization
      @viewer_teammate = viewer_teammate
      @viewer_person = viewer_person
      @health = normalize_health(health)
      @teammate_id = teammate_id.presence
      @kind = normalize_kind(kind)
    end

    def call
      rows = build_rows
      {
        rows: rows,
        filtered_rows: filter_rows(rows),
        spotlight_stats: spotlight_stats(rows),
        health: health,
        teammate_id: teammate_id,
        kind: kind,
        people: people_for_filter
      }
    end

    private

    attr_reader :organization, :viewer_teammate, :viewer_person, :health, :teammate_id, :kind

    def normalize_health(value)
      key = value.to_s
      HEALTH_FILTERS.include?(key) ? key : DEFAULT_HEALTH
    end

    def normalize_kind(value)
      key = value.to_s
      TYPE_FILTERS.include?(key) ? key : nil
    end

    def responsible_teammates
      @responsible_teammates ||= begin
        ids = [viewer_teammate.id] + direct_report_ids
        CompanyTeammate.where(id: ids).includes(:person).index_by(&:id).values_at(*ids).compact
      end
    end

    def direct_report_ids
      EmploymentTenure
        .where(manager_teammate: viewer_teammate, company: organization, ended_at: nil)
        .where.not(teammate_id: viewer_teammate.id)
        .distinct
        .pluck(:teammate_id)
    end

    def people_for_filter
      responsible_teammates.map do |teammate|
        {
          id: teammate.id,
          name: teammate.person&.display_name.presence || teammate.person&.casual_name.presence || "Teammate"
        }
      end
    end

    def build_rows
      records_by_teammate = CheckInsHealthEngagementHealthSupport.records_by_teammate_id(
        organization: organization,
        teammate_ids: responsible_teammates.map(&:id)
      )
      open_by_key = open_check_ins_by_key
      ratings_by_key = official_ratings_by_key

      responsible_teammates.flat_map do |teammate|
        eh_by_key = EngagementHealth::UpNextSupport.index_items_by_key(records_by_teammate[teammate.id] || [])
        role = teammate.id == viewer_teammate.id ? :employee : :manager
        person_for_queue = role == :employee ? viewer_person : (teammate.current_manager || viewer_person)
        items = CheckIns::SingleItemCheckInNextItemService.call(
          teammate: teammate,
          organization: organization,
          current_person: person_for_queue,
          current_type: :position,
          current_id: nil
        )[:ordered_items].to_a

        items.map { |item| build_row(teammate, item, eh_by_key, open_by_key, ratings_by_key, role) }
      end.sort_by { |row| sort_tuple(row) }
    end

    def build_row(teammate, item, eh_by_key, open_by_key, ratings_by_key, role)
      eh_item = EngagementHealth::UpNextSupport.find_item(eh_by_key, item)
      status = eh_item&.status.presence || status_from_bucket(item[:bucket])
      key = row_key(teammate.id, item)
      open_check_in = open_by_key[key]
      last_finalized_at = parse_time(eh_item&.inputs&.dig("last_event_at")) || item[:bucket_activity_at]

      {
        teammate: teammate,
        employee_name: teammate.person&.display_name.presence || teammate.person&.casual_name.presence || "Teammate",
        type: item[:type],
        id: item[:id],
        name: item[:name],
        status: status,
        role: role,
        next_step: next_step_for(role, teammate, open_check_in, status),
        your_side_complete: your_side_complete?(role, open_check_in),
        last_finalized_at: last_finalized_at,
        official_rating: ratings_by_key[key],
        url: item_url(teammate, item)
      }
    end

    def status_from_bucket(bucket)
      case bucket
      when CheckIns::SingleItemCheckInNextItemService::BUCKET_GREEN
        EngagementHealth::HEALTHY
      when CheckIns::SingleItemCheckInNextItemService::BUCKET_YELLOW
        EngagementHealth::WARNING
      else
        EngagementHealth::NEEDS_ATTENTION
      end
    end

    def next_step_for(role, teammate, open_check_in, status)
      return "Start check-in" if open_check_in.blank?
      return "On track" if status == EngagementHealth::HEALTHY && both_sides_complete?(open_check_in)

      employee_done = open_check_in.employee_completed_at.present?
      manager_done = open_check_in.manager_completed_at.present?
      return "Ready for joint review" if employee_done && manager_done

      if role == :employee
        employee_done ? waiting_on_manager_copy(teammate) : "Complete as Employee"
      else
        manager_done ? waiting_on_employee_copy(teammate) : "Complete as Manager"
      end
    end

    def your_side_complete?(role, open_check_in)
      return false if open_check_in.blank?

      employee_done = open_check_in.employee_completed_at.present?
      manager_done = open_check_in.manager_completed_at.present?
      return false if employee_done && manager_done

      role == :employee ? employee_done : manager_done
    end

    def waiting_on_manager_copy(teammate)
      name = person_list_name(teammate.current_manager)
      name.present? ? "Waiting on #{name}" : "Waiting on manager"
    end

    def waiting_on_employee_copy(teammate)
      name = person_list_name(teammate.person)
      name.present? ? "Waiting on #{name}" : "Waiting on employee"
    end

    def person_list_name(person)
      person&.display_name.presence || person&.casual_name.presence
    end

    def both_sides_complete?(open_check_in)
      open_check_in.employee_completed_at.present? && open_check_in.manager_completed_at.present?
    end

    def item_url(teammate, item)
      helpers = Rails.application.routes.url_helpers
      case item[:type]
      when :aspiration
        helpers.organization_teammate_aspiration_path(organization, teammate, item[:id])
      when :assignment
        helpers.organization_teammate_assignment_path(organization, teammate, item[:id])
      when :position
        helpers.position_check_in_organization_teammate_path(organization, teammate)
      end
    end

    def sort_tuple(row)
      CheckIns::RequiredCheckInUrgencySort.sort_tuple(
        row[:status],
        row[:type],
        row[:last_finalized_at],
        row[:official_rating]
      ) + [row[:employee_name].to_s.downcase, row[:name].to_s.downcase]
    end

    def filter_rows(rows)
      rows.select do |row|
        health_match?(row[:status]) &&
          (teammate_id.blank? || row[:teammate].id.to_s == teammate_id.to_s) &&
          (kind.blank? || row[:type].to_s == kind)
      end
    end

    def health_match?(status)
      case health
      when "all" then true
      when "needs_work" then NEEDS_WORK_STATUSES.include?(status)
      else status == health
      end
    end

    def spotlight_stats(rows)
      {
        total: rows.size,
        healthy_count: rows.count { |row| row[:status] == EngagementHealth::HEALTHY },
        warning_count: rows.count { |row| row[:status] == EngagementHealth::WARNING },
        needs_attention_count: rows.count { |row| row[:status] == EngagementHealth::NEEDS_ATTENTION }
      }
    end

    def open_check_ins_by_key
      ids = responsible_teammates.map(&:id)
      result = {}
      PositionCheckIn.where(teammate_id: ids).open.find_each do |check_in|
        result[row_key(check_in.teammate_id, type: :position, id: nil)] = check_in
      end
      AssignmentCheckIn.where(teammate_id: ids).open.find_each do |check_in|
        result[row_key(check_in.teammate_id, type: :assignment, id: check_in.assignment_id)] = check_in
      end
      AspirationCheckIn.where(teammate_id: ids).open.find_each do |check_in|
        result[row_key(check_in.teammate_id, type: :aspiration, id: check_in.aspiration_id)] = check_in
      end
      result
    end

    def official_ratings_by_key
      ids = responsible_teammates.map(&:id)
      result = {}
      latest_closed(PositionCheckIn.where(teammate_id: ids)).each do |check_in|
        result[row_key(check_in.teammate_id, type: :position, id: nil)] = rating_for(check_in)
      end
      latest_closed(AssignmentCheckIn.where(teammate_id: ids)).each do |check_in|
        key = row_key(check_in.teammate_id, type: :assignment, id: check_in.assignment_id)
        result[key] ||= rating_for(check_in)
      end
      latest_closed(AspirationCheckIn.where(teammate_id: ids)).each do |check_in|
        key = row_key(check_in.teammate_id, type: :aspiration, id: check_in.aspiration_id)
        result[key] ||= rating_for(check_in)
      end
      result
    end

    def latest_closed(scope)
      scope.closed.order(official_check_in_completed_at: :desc)
    end

    def rating_for(check_in)
      check_in.try(:official_rating).presence || check_in.try(:manager_rating)
    end

    def row_key(teammate_id, item = nil, type: nil, id: nil)
      type ||= item[:type]
      id = item[:id] if item
      entity = type.to_sym == :position ? "none" : id
      "#{teammate_id}:#{type}:#{entity}"
    end

    def parse_time(value)
      return nil if value.blank?
      return value if value.respond_to?(:to_time)

      Time.zone.parse(value.to_s)
    rescue ArgumentError, TypeError
      nil
    end
  end
end
