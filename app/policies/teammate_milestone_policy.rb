class TeammateMilestonePolicy < ApplicationPolicy
  def new?
    create?
  end

  def create?
    # Any authenticated teammate can award milestones
    return false unless viewing_teammate
    return false if viewing_teammate.terminated?
    true
  end

  def show?
    return true if admin_bypass?
    return false unless viewing_teammate && record
    return false if viewing_teammate.terminated?
    
    # Teammate who was awarded can view
    return true if viewing_teammate == record.teammate

    # The certifier already knows, and has to see it to announce it
    return true if viewing_teammate == record.certifying_teammate
    
    # Managers of the teammate (people above them) can view
    return true if viewing_teammate.in_managerial_hierarchy_of?(record.teammate)
    
    # Anyone with can_manage_employment? permission on the awarded teammate's company_teammate
    return true if viewing_teammate.can_manage_employment? && 
                  viewing_teammate.organization == record.teammate.organization
    
    # If the milestone is published to the company, anyone in the organization can view
    return true if record.published? && viewing_teammate.organization == record.teammate.organization
    
    false
  end

  def publish?
    return false unless viewing_teammate && record
    return false if viewing_teammate.terminated?
    
    # Receiver can publish
    return true if viewing_teammate == record.teammate
    
    # Certifier can publish
    return true if viewing_teammate == record.certifying_teammate
    
    # Managers can publish
    return true if viewing_teammate.in_managerial_hierarchy_of?(record.teammate)
    
    # People with manage_employment permission can publish
    return true if viewing_teammate.can_manage_employment? && 
                  viewing_teammate.organization == record.teammate.organization
    
    false
  end

  def unpublish?
    # Same permissions as publish
    publish?
  end

  def publish_to_public_profile?
    return false unless viewing_teammate && record
    return false if viewing_teammate.terminated?
    
    # Only the receiver (teammate who was awarded) can publish to their public profile
    viewing_teammate == record.teammate
  end

  def unpublish_from_public_profile?
    publish_to_public_profile?
  end

  def certificate?
    show?
  end

  # Recipients keep sharing their own certificate across orgs and after they leave.
  def share_certificate?
    return false unless viewing_teammate && record

    viewing_teammate.person_id == record.teammate.person_id
  end

  # Only the recipient picks how their certificate looks; everyone else previews.
  def save_certificate_style?
    share_certificate?
  end

  # The certifier, or anyone above the certifier, makes sure the recipient hears about it.
  def announce?
    return false unless viewing_teammate && record&.certifying_teammate
    return false if viewing_teammate.terminated?
    return true if admin_bypass?
    return true if viewing_teammate == record.certifying_teammate

    viewing_teammate.in_managerial_hierarchy_of?(record.certifying_teammate)
  end

  def notify_recipient?
    announce?
  end

  def mark_told_in_person?
    announce? && !record.told_in_person?
  end

  def start_announcing_observation?
    announce?
  end

  def post_to_hall?
    announce? && record.hall_post_notification.blank?
  end

  # Anyone (including signed-out visitors) may view a certificate the recipient made public.
  def public_certificate?
    record.public_profile_published? && record.effective?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless viewing_teammate
      
      # Users can see milestones for:
      # 1. Their own milestones
      # 2. Milestones for teammates they manage
      # 3. All milestones if they have manage_employment permission
      
      if viewing_teammate.can_manage_employment?
        # If they have manage_employment, show all milestones in their organization
        scope.joins(:company_teammate)
             .where(teammates: { organization_id: viewing_teammate.organization_id })
      else
        # Otherwise, only show their own milestones and milestones for their reports
        teammate_ids = [viewing_teammate.id]
        
        # Get all reports using EmployeeHierarchyQuery
        reports = EmployeeHierarchyQuery.new(
          person: viewing_teammate.person,
          organization: viewing_teammate.organization
        ).call
        
        report_teammate_ids = CompanyTeammate
          .where(organization: viewing_teammate.organization, person_id: reports.map { |r| r[:person_id] })
          .pluck(:id)
        
        teammate_ids.concat(report_teammate_ids)
        
        scope.where(teammate_id: teammate_ids)
      end
    end
  end
end

