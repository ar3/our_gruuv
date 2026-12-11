module AssignmentsHelper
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
end
