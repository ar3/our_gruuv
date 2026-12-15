module AssignmentsHelper
  ASSIGNMENT_INDEX_SORT_OPTIONS = [
    ["Department and Title", "department_and_title"],
    ["Title", "title"],
    ["Company", "company"],
    ["Outcomes", "outcomes"],
    ["Abilities", "abilities"]
  ].freeze

  ASSIGNMENT_INDEX_VIEW_OPTIONS = [
    ["Table", "table"],
    ["Quick View", "quick_view"]
  ].freeze

  ASSIGNMENT_INDEX_SPOTLIGHT_OPTIONS = [
    ["By Department", "by_department"],
    ["None", "none"]
  ].freeze

  def assignments_index_path_with(organization, overrides = {})
    query = request.query_parameters.stringify_keys.merge(overrides.stringify_keys)
    query = query.except("controller", "action", "id", "organization_id")
    query = query.compact_blank
    organization_assignments_path(organization, query)
  end

  def assignments_quick_view_index_path(organization, assignment, overrides = {})
    assignments_index_path_with(
      organization,
      { view: "quick_view", assignment: assignment.id }.merge(overrides)
    )
  end

  def assignment_index_quick_view?(view = @current_view)
    view.to_s == "quick_view"
  end

  def assignments_quick_view_department_open?(node, selected_assignment)
    return false if selected_assignment.blank?

    Array(node.assignments).any? { |assignment| assignment.id == selected_assignment.id } ||
      Array(node.children).any? { |child| assignments_quick_view_department_open?(child, selected_assignment) }
  end

  def assignments_quick_view_department_direct_count(node)
    Array(node.assignments).size
  end

  def assignments_quick_view_department_total_count(node)
    assignments_quick_view_department_direct_count(node) +
      Array(node.children).sum { |child| assignments_quick_view_department_total_count(child) }
  end

  def assignment_index_sort_label(field = @current_sort)
    ASSIGNMENT_INDEX_SORT_OPTIONS.find { |_label, value| value == field.to_s }&.first || "Department and Title"
  end

  def assignment_index_view_label(view = @current_view)
    ASSIGNMENT_INDEX_VIEW_OPTIONS.find { |_label, value| value == view.to_s }&.first || "Table"
  end

  def assignment_index_spotlight_label(spotlight = @current_spotlight)
    ASSIGNMENT_INDEX_SPOTLIGHT_OPTIONS.find { |_label, value| value == spotlight.to_s }&.first || "By Department"
  end

  def assignment_index_direction_outcome_label(field, direction)
    descending = direction.to_s == "desc"
    case field.to_s
    when "title", "company", "department_and_title"
      descending ? "Z to A" : "A to Z"
    when "outcomes", "abilities"
      descending ? "Most first" : "Fewest first"
    else
      descending ? "Descending" : "Ascending"
    end
  end

  def assignment_index_direction_toggle_label(field = @current_sort, direction = @current_direction)
    next_direction = direction.to_s == "asc" ? "desc" : "asc"
    "Sort #{assignment_index_direction_outcome_label(field, next_direction)}"
  end

  def assignment_index_direction_toggle_path(organization, field = @current_sort, direction = @current_direction)
    next_direction = direction.to_s == "asc" ? "desc" : "asc"
    assignments_index_path_with(organization, sort: field, direction: next_direction)
  end

  def assignments_current_view_name
    return 'Assignment View' unless action_name

    if controller_path == 'organizations/assignments/maap_clarity'
      return 'Consult OG'
    end

    if controller_path == 'organizations/assignments/maap_proposals'
      return all_proposed_edits_label(@assignment)
    end
    
    # Check if we're in public view
    if request.path.include?('/public_maap/assignments/')
      return 'Public View'
    end
    
    # Check if we're in ability milestones view
    if request.path.include?('/ability_milestones')
      return 'Manage Ability Milestones'
    end
    
    # Check if we're in edit view
    if action_name == 'edit' && controller_name == 'assignments'
      return 'Edit Assignment'
    end
    
    # Check if we're in teammate view
    if @teammate.present? && request.path.include?('/teammates/')
      return 'Teammate View'
    end
    
    # Check if we're in person view
    if @person.present? && !@teammate.present? && request.path.include?('/people/')
      return 'Person View'
    end
    
    # Default to Organization View
    'Organization View'
  end

  def assignment_outcome_type_options
    AssignmentOutcome.type_options
  end

  def assignment_outcome_type_label(outcome_or_type)
    if outcome_or_type.respond_to?(:type_label)
      outcome_or_type.type_label
    else
      AssignmentOutcome.type_label(outcome_or_type)
    end
  end

  def assignment_outcome_type_badge_class(outcome)
    outcome.respond_to?(:type_badge_class) ? outcome.type_badge_class : "bg-info"
  end

  # Left-border accent for grouped outcome callouts (replaces per-item type pills).
  def assignment_outcome_border_class(outcome_or_type)
    type = if outcome_or_type.respond_to?(:outcome_type) || outcome_or_type.is_a?(Hash)
      AssignmentOutcome.outcome_type_for(outcome_or_type)
    else
      outcome_or_type.to_s.presence || "quantitative"
    end

    "assignment-outcome--#{type}"
  end

  def grouped_assignment_outcomes(outcomes)
    AssignmentOutcome.grouped_for_display(outcomes)
  end

  def assignment_outcomes_in_type_order(outcomes)
    AssignmentOutcome.sorted_for_display(outcomes)
  end

  # Outcomes often start with "# " or "## " as literal labels, not headings.
  # Keep those hashes visible; allow ###+ to remain markdown headings.
  def normalize_assignment_outcome_markdown(text)
    text.to_s.gsub(/^(\#{1,2})(?!\#)/m) { "\\#{$1}" }
  end

  def render_assignment_outcome_markdown(text)
    render_markdown(normalize_assignment_outcome_markdown(text))
  end

  def assignment_outcome_management_relationship_label(filter_value)
    return nil unless filter_value.present?
    
    case filter_value
    when 'direct_employee'
      'Actively a direct employee of the Assignment holder'
    when 'direct_manager'
      'Actively the direct manager of the Assignment holder'
    when 'no_relationship'
      'No managerial relationship with assignment holder'
    else
      filter_value.humanize
    end
  end

  def assignment_outcome_team_relationship_label(filter_value)
    return nil unless filter_value.present?
    
    case filter_value
    when 'same_team'
      'On the same team as the Assignment holder'
    when 'different_team'
      'Not on the same team as the Assignment holder'
    else
      filter_value.humanize
    end
  end

  def assignment_outcome_consumer_assignment_label(filter_value, assignment)
    return nil unless filter_value.present?
    
    consumer_assignments = assignment.consumer_assignments.order(:title)
    assignment_list = if consumer_assignments.any?
      consumer_assignments.map(&:title).join(', ')
    else
      'associated assignment that can be defined'
    end
    
    case filter_value
    when 'active_consumer'
      "Teammates who ARE taking on: #{assignment_list}"
    when 'not_consumer'
      "Teammates who ARE NOT taking on: #{assignment_list}"
    else
      filter_value.humanize
    end
  end

  # PaperTrail whodunnit is CompanyTeammate id (legacy: Person id). Used on assignment audit UI.
  def assignment_paper_trail_actor_casual_name(_assignment, version)
    paper_trail_whodunnit_casual_name(version)
  end

  def assignment_audit_created_meta(assignment)
    first_version = assignment.versions.order(:created_at).first
    [
      paper_trail_whodunnit_casual_name(first_version),
      assignment.created_at
    ]
  end

  def assignment_audit_last_updated_meta(assignment)
    last_update = assignment.versions.where(event: 'update').order(created_at: :desc).first
    if last_update
      [paper_trail_whodunnit_casual_name(last_update), last_update.created_at]
    else
      first_version = assignment.versions.order(:created_at).first
      [paper_trail_whodunnit_casual_name(first_version), assignment.updated_at]
    end
  end

  def proposal_status_badge_class(status)
    case status.to_s
    when "draft" then "bg-secondary"
    when "submitted" then "bg-primary"
    when "applied" then "bg-success"
    when "rejected" then "bg-danger"
    else "bg-secondary"
    end
  end

  def open_maap_proposals_count(assignment)
    assignment.maap_proposals.open_proposals.count
  end

  def all_proposed_edits_label(assignment)
    "All proposed edits (#{open_maap_proposals_count(assignment)})"
  end

  # Linked Playbook/Handbook docs the current viewer may open (Pundit).
  def assignment_viewable_handbook_clarity_documents(assignment, documents: nil)
    docs = documents || assignment.handbook_clarity_documents
    docs = docs.includes(:owner, :blocks) if docs.respond_to?(:includes)
    Array(docs).select { |document| policy(document).show? }
  end

  # Org-wide or public Playbook/Handbook docs for public MAAP title/link listing.
  def assignment_public_handbook_clarity_documents(assignment)
    docs = assignment.handbook_clarity_documents
    docs = docs.includes(:owner, :blocks) if docs.respond_to?(:includes)
    Array(docs).select do |document|
      document.publicly_viewable? || assignment_org_wide_handbook_document?(document, assignment)
    end
  end

  def assignment_org_wide_handbook_document?(document, assignment)
    document.viewer_type == "Organization" && document.viewer_id == assignment.company_id
  end

  # Phase 5: handbook blob is hidden everywhere; Clarity playbooks are the home.
  def assignment_show_handbook_blob?(_assignment, viewable_handbook_documents: nil)
    false
  end
end
