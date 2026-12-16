module SeatsHelper
  STATE_QUICK_FILTER_CUSTOM_TOOLTIP =
    "Status must be set in Customize View".freeze

  SEAT_INDEX_SORT_OPTIONS = [
    ["Seat needed by", "seat_needed_by"],
    ["Title", "title"],
    ["State", "state"],
    ["Created date", "created_at"]
  ].freeze

  SEAT_INDEX_VIEW_OPTIONS = [
    ["Table", "table"],
    ["Table with Employee", "table_with_employee"],
    ["MAAP Maturity/Health View", "seat_maap_health"],
    ["Seat hierarchy", "seat_hierarchy"],
    ["Quick View", "quick_view"]
  ].freeze

  SEAT_INDEX_SPOTLIGHT_OPTIONS = [
    ["Coverage overview", "coverage_overview"],
    ["None", "none"]
  ].freeze

  SEAT_STATE_QUICK_FILTER_OPTIONS = [
    [:filled, "Filled only"],
    [:unfilled, "Unfilled only"],
    [:all_open, "All Open"],
    [:draft, "Draft only"],
    [:all, "All"]
  ].freeze

  def seats_index_path_with(organization, overrides = {})
    query = request.query_parameters.stringify_keys.merge(overrides.stringify_keys)
    query = query.except("controller", "action", "id", "organization_id")
    query = query.compact_blank
    organization_seats_path(organization, query)
  end

  def seat_index_sort_label(field = @current_sort)
    SEAT_INDEX_SORT_OPTIONS.find { |_label, value| value == field.to_s }&.first || "Seat needed by"
  end

  def seat_index_view_label(view = @current_view)
    SEAT_INDEX_VIEW_OPTIONS.find { |_label, value| value == view.to_s }&.first || view.to_s.humanize
  end

  def seat_index_quick_view?(view = @current_view)
    view.to_s == "quick_view"
  end

  def seats_quick_view_seat_index_path(organization, seat, overrides = {})
    seats_index_path_with(
      organization,
      { view: "quick_view", seat: seat.id, qv_title: nil }.merge(overrides)
    )
  end

  def seats_quick_view_title_index_path(organization, title, overrides = {})
    seats_index_path_with(
      organization,
      { view: "quick_view", qv_title: title.id, seat: nil }.merge(overrides)
    )
  end

  def seats_quick_view_department_open?(node, selected_seat:, selected_title:)
    return true if selected_title.present? && seats_quick_view_department_contains_title?(node, selected_title)
    return true if selected_seat.present? && seats_quick_view_department_contains_seat?(node, selected_seat)

    false
  end

  def seats_quick_view_title_open?(title_node, selected_seat:, selected_title:)
    return true if selected_title.present? && selected_title.id == title_node.title.id
    return true if selected_seat.present? && Array(title_node.seats).any? { |seat| seat.id == selected_seat.id }

    false
  end

  def seats_quick_view_department_direct_count(node)
    Array(node.titles).sum { |title_node| Array(title_node.seats).size }
  end

  def seats_quick_view_department_total_count(node)
    seats_quick_view_department_direct_count(node) +
      Array(node.children).sum { |child| seats_quick_view_department_total_count(child) }
  end

  def seats_quick_view_title_direct_count(title_node)
    Array(title_node.seats).size
  end

  def seats_quick_view_department_contains_title?(node, title)
    Array(node.titles).any? { |title_node| title_node.title.id == title.id } ||
      Array(node.children).any? { |child| seats_quick_view_department_contains_title?(child, title) }
  end

  def seats_quick_view_department_contains_seat?(node, seat)
    Array(node.titles).any? { |title_node| Array(title_node.seats).any? { |row| row.id == seat.id } } ||
      Array(node.children).any? { |child| seats_quick_view_department_contains_seat?(child, seat) }
  end

  def seat_index_spotlight_label(spotlight = @current_spotlight)
    SEAT_INDEX_SPOTLIGHT_OPTIONS.find { |_label, value| value == spotlight.to_s }&.first || "Coverage overview"
  end

  def seat_index_direction_outcome_label(field, direction)
    descending = direction.to_s == "desc"
    case field.to_s
    when "title", "state"
      descending ? "Z to A" : "A to Z"
    when "seat_needed_by", "created_at"
      descending ? "Newest first" : "Oldest first"
    else
      descending ? "Descending" : "Ascending"
    end
  end

  def seat_index_direction_toggle_label(field = @current_sort, direction = @current_direction)
    next_direction = direction.to_s == "asc" ? "desc" : "asc"
    "Sort #{seat_index_direction_outcome_label(field, next_direction)}"
  end

  def seat_index_direction_toggle_path(organization, field = @current_sort, direction = @current_direction)
    next_direction = direction.to_s == "asc" ? "desc" : "asc"
    seats_index_path_with(organization, sort: field, direction: next_direction)
  end

  # :all / :filled / :unfilled / :all_open / :draft when filters match a neat preset; :custom otherwise.
  # Unfilled = open only. All Open = open + filled (active seats; excludes draft/archived).
  def seat_state_quick_filter_selection(filters)
    states = Array(filters && filters[:state]).map(&:to_s).reject(&:blank?).uniq.sort
    return :all if states.empty?
    return :filled if states == %w[filled]
    return :unfilled if states == %w[open]
    return :all_open if states == %w[filled open]
    return :draft if states == %w[draft]

    :custom
  end

  def seat_state_quick_filter_path(organization, selection)
    case selection.to_sym
    when :filled
      seats_index_path_with(organization, state: %w[filled])
    when :unfilled
      seats_index_path_with(organization, state: %w[open])
    when :all_open
      seats_index_path_with(organization, state: %w[open filled])
    when :draft
      seats_index_path_with(organization, state: %w[draft])
    when :all
      seats_index_path_with(organization, state: nil)
    else
      raise ArgumentError, "Unknown seat state quick filter selection: #{selection}"
    end
  end

  def seats_has_direct_reports_path(organization, value)
    seats_index_path_with(organization, has_direct_reports: value)
  end

  def seat_state_badge_class(state)
    case state.to_s
    when 'draft'
      'bg-secondary'
    when 'being_considered'
      'bg-info'
    when 'open'
      'bg-success'
    when 'filled'
      'bg-primary'
    when 'closed'
      'bg-warning text-dark'
    when 'archived'
      'bg-dark'
    else
      'bg-secondary'
    end
  end

  def seat_state_description(state)
    case state.to_s
    when 'draft'
      'Draft — still putting it together'
    when 'being_considered'
      'Being Considered — put together, not yet approved'
    when 'open'
      'Open / unfilled — approved and unfilled'
    when 'filled'
      'Open / filled — approved and filled'
    when 'closed'
      'Closed — was open, closed for now'
    when 'archived'
      'Archived — never filled, no longer needed'
    else
      'Unknown state'
    end
  end

  def seat_state_option_label(seat, state)
    case state.to_s
    when 'draft'
      'Draft'
    when 'being_considered'
      'Being Considered'
    when 'open'
      seat.ever_filled? ? 'Open, previously filled' : 'Open / unfilled'
    when 'filled'
      'Open / filled'
    when 'closed'
      'Closed'
    when 'archived'
      'Archived'
    else
      state.to_s.humanize
    end
  end

  def seat_state_options_for_select(seat)
    current = seat.state.to_s
    ([[seat_state_option_label(seat, current), current]] +
      seat.allowed_manual_state_transitions.map { |state| [seat_state_option_label(seat, state), state] }
    ).uniq { |(_label, value)| value }
  end

  def open_seat_maap_proposals_count(seat)
    seat.maap_proposals.open_proposals.count
  end

  def all_proposed_seat_edits_label(seat)
    "All proposed edits (#{open_seat_maap_proposals_count(seat)})"
  end

  # Department-grouped seat options for reports-to selects.
  # Label: "Status · Seat name" and, when filled, " (casual name)".
  # Callers typically pass other seats in the org; the currently selected seat is
  # always included even when otherwise filtered out so the existing value remains selectable.
  def seats_grouped_options_for_select(organization, seats:, selected_seat_id: nil)
    seats_list = Array(seats).dup
    if selected_seat_id.present? && seats_list.none? { |seat| seat.id.to_s == selected_seat_id.to_s }
      selected = Seat.for_organization(organization)
                     .includes(:title, employment_tenures: { company_teammate: :person })
                     .find_by(id: selected_seat_id)
      seats_list << selected if selected
    end

    return "" if seats_list.blank?

    seats_by_department = seats_list.group_by { |seat| seat.title&.department }
    ordered_keys = seats_by_department.keys.sort_by { |dept| dept ? [1, dept.display_name.to_s.downcase] : [0, ""] }

    grouped_options = ordered_keys.map do |department|
      label =
        if department
          department_hierarchy_display(department).presence || department.display_name
        else
          "Company-wide"
        end
      choices = seats_by_department[department]
                .sort_by { |seat| [seat.state.to_s, seat.display_name.to_s.downcase] }
                .map { |seat| seat_select_option(seat) }
      [label, choices]
    end

    grouped_options_for_select(grouped_options, selected_seat_id)
  end

  def seat_select_option(seat)
    label = "#{seat.state_display_label} · #{seat.display_name}"
    person = seat.employment_tenures.find { |tenure| tenure.ended_at.nil? }&.teammate&.person
    label = "#{label} (#{person.casual_name})" if person&.casual_name.present?
    [label, seat.id]
  end

  def seat_select_label(seat)
    seat_select_option(seat).first
  end
end
