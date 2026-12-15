class OrganizationPolicy < ApplicationPolicy
  def show?
    admin_bypass? || true # Anyone can view organization details
  end

  def manage_employment?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    admin_bypass? || viewing_teammate.can_manage_employment?
  end

  def manage_billing?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    admin_bypass? || viewing_teammate.can_manage_billing?
  end

  def view_billing?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end
  
  def create_employment?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    admin_bypass? || viewing_teammate.can_create_employment?
  end

  def manage_maap?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    admin_bypass? || maap_teammate_for_record&.can_manage_maap?
  end

  def manage_assignments?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    admin_bypass? || maap_teammate_for_record&.can_manage_maap?
  end

  def view_feedback_requests?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  def manage_departments_and_teams?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || viewing_teammate.can_manage_departments_and_teams?
  end

  def create?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?

    # Creating new organizations uses employment management permission
    admin_bypass? || viewing_teammate.can_manage_employment?
  end

  def update?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?

    # Use employment management permission for organizations
    admin_bypass? || viewing_teammate.can_manage_employment?
  end

  def archive?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?

    # Use employment management permission for organizations
    admin_bypass? || viewing_teammate.can_manage_employment?
  end

  def destroy?
    # Destroy is disabled - use archive instead
    false
  end

  def protect_flow?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return false unless viewing_teammate.employed?

    # Any employed teammate can open Overall Health; ICs see only their own card.
    true
  end

  def talent_density?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return false unless viewing_teammate.employed?
    return true if admin_bypass?
    return true if viewing_teammate.can_manage_employment?

    viewing_teammate.has_direct_reports?
  end

  def talent_density_explainer?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return false unless viewing_teammate.employed?

    admin_bypass? || organization_in_hierarchy?
  end

  def check_ins_health?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return false unless viewing_teammate.employed?
    admin_bypass? || organization_in_hierarchy?
  end

  # Expectations Compliance roster — same audience as health dashboards.
  alias_method :expectations_compliance?, :check_ins_health?

  # Validation Coach Inbox — same audience as health dashboards for now.
  def coach_inbox?
    check_ins_health?
  end

  # MAAP Cleanup Inbox — any employed teammate in this org for now.
  def maap_cleanup_inbox?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return false unless viewing_teammate.employed?

    true
  end

  # Milestone integrity — manage employment, or ability maintainers (scoped in the inbox builder).
  def milestone_integrity_inbox?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return true if admin_bypass?
    return true if viewing_teammate.can_manage_employment?
    return true if ObjectMaintainer.covers_teammate_as_ability_maintainer?(viewing_teammate)

    false
  end

  # Beta MAAP Suggestion chat (kind seat_suggestion) — any employed teammate in this org.
  def seat_suggestion?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return false unless viewing_teammate.employed?

    true
  end

  def goals_health?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return false unless viewing_teammate.employed?
    admin_bypass? || organization_in_hierarchy?
  end

  # Team Goal Confidence health — same audience as Goals Health.
  def teams_health?
    goals_health?
  end

  # Teammates Health — people Engagement Health signals by department; org-wide.
  def teammates_health?
    show?
  end

  def milestones_health?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return false unless viewing_teammate.employed?
    admin_bypass? || organization_in_hierarchy?
  end

  def observations_health?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return false unless viewing_teammate.employed?
    admin_bypass? || organization_in_hierarchy?
  end

  def assignment_survey?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return false unless viewing_teammate.employed?

    admin_bypass? || organization_in_hierarchy?
  end

  def assignment_survey_results?
    assignment_survey?
  end

  def view_prompts?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  def view_observations?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  def view_seats?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    return false unless viewing_teammate.employed?
    admin_bypass? || true
  end

  # Seats · Health — seat map accuracy (same audience as viewing Seats).
  def seats_health?
    view_seats?
  end

  def view_goals?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  def view_abilities?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  # Abilities · Health — Expectation Alignment shell (scoring ships later).
  def abilities_health?
    view_abilities?
  end

  def view_assignments?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  # Assignments · Health — same audience as viewing Assignments (clarity is everyone's job).
  def assignments_health?
    view_assignments?
  end

  # Clarity Library · Health / Insights — org teammates who can browse the library.
  def clarity_library_health?
    show?
  end

  def view_assignment_flows?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    return false unless viewing_teammate.employed?
    admin_bypass? || true
  end

  def update_cytoscape_graph_layout?
    view_assignment_flows? && manage_assignments?
  end

  def view_aspirations?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  # Values · Health — same audience as viewing Aspirational Values.
  def values_health?
    view_aspirations?
  end

  def positions_health?
    view_titles?
  end

  # Departments · Health — Title / Position / Assignment EAS rollups by department.
  def departments_health?
    view_titles?
  end

  def view_titles?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  def view_prompt_templates?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    return false unless viewing_teammate.employed?
    admin_bypass? || true
  end

  def view_bulk_sync_events?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  def view_search?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  def download_company_teammates_csv?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    admin_bypass? || viewing_teammate.can_manage_employment?
  end

  def download_bulk_csv?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    return false unless viewing_teammate.employed?
    admin_bypass? || true
  end

  def view_bulk_download_history?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  def download_any_bulk_download?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || viewing_teammate.can_manage_employment?
  end

  def download_own_bulk_download?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || true
  end

  def customize_company?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    admin_bypass? || viewing_teammate.can_customize_company?
  end

  # Any active teammate in hierarchy can see the nav link to Slack settings (page access is separate).
  def view_slack_settings?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return false unless viewing_teammate.employed?
    admin_bypass? || organization_in_hierarchy?
  end

  # Any active teammate in hierarchy can see the nav link to company preferences (edit page access is separate).
  def view_company_preferences?
    return false unless viewing_teammate
    return false unless organization_in_hierarchy?
    return false unless viewing_teammate.employed?
    admin_bypass? || true
  end

  # Read-only org-wide defaults: any teammate with active employment in this org, or MAAP managers.
  def view_position_eligibility_defaults?
    return false unless viewing_teammate
    return false unless record == viewing_teammate.organization
    return true if admin_bypass?
    return true if manage_maap?

    viewing_teammate.person&.active_employment_tenure_in?(record)
  end

  private

  # Fresh DB read so permission changes apply (matches PositionPolicy pattern; avoids stale teammate in tests).
  def maap_teammate_for_record
    CompanyTeammate.find_by(person_id: viewing_teammate.person_id, organization_id: record.id)
  end

  def organization_in_hierarchy?
    return false unless viewing_teammate
    teammate_org = viewing_teammate.organization
    return false unless teammate_org
    
    # For new records (not persisted), check if parent is in hierarchy
    if record.new_record?
      if record.parent_id.present?
        parent = Organization.find_by(id: record.parent_id)
        return false unless parent
        # Use ID comparison for reliability
        return parent.id == teammate_org.id || teammate_org.self_and_descendants.map(&:id).include?(parent.id)
      end
      # If no parent_id for new record, it's being created at root level - allow
      return true
    end
    
    # For persisted records, check if:
    # 1. Record is the teammate's organization
    # 2. Record is in teammate's organization hierarchy (descendant)
    # 3. Teammate's organization is in record's hierarchy (ancestor/descendant relationship)
    record.id == teammate_org.id || 
      teammate_org.self_and_descendants.map(&:id).include?(record.id) ||
      record.self_and_descendants.map(&:id).include?(teammate_org.id)
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless viewing_teammate
      person = viewing_teammate.person
      if person&.admin?
        scope.all
      else
        scope.all # Organizations are generally viewable by all authenticated users
      end
    end
  end
end
