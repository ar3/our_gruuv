# frozen_string_literal: true

class DocumentPolicy < ApplicationPolicy
  def index?
    return true if admin_bypass?
    return false unless viewing_teammate

    same_organization?
  end

  def show?
    return true if admin_bypass?
    return false unless record&.organization_id
    return true if record.publicly_viewable?
    return false unless viewing_teammate
    return false unless same_organization_for_record?
    return true if library_admin_sees_all?

    record.viewable_by?(viewing_teammate)
  end

  def create?
    return true if admin_bypass?
    return false unless viewing_teammate

    # Any org teammate can create a document they will own/edit.
    same_organization?
  end

  def update?
    return true if admin_bypass?
    return false unless viewing_teammate
    return false unless record&.organization_id
    return false unless same_organization_for_record?

    clarity_library_admin? || owner_editor?
  end

  # Anyone who can view can open the editor and autosave a private draft.
  # Anonymous public readers cannot draft.
  def edit?
    return false unless viewing_teammate

    show?
  end

  def autosave_draft?
    edit?
  end

  def discard_draft?
    edit?
  end

  def review_draft?
    edit?
  end

  # Only owners / Library co-owners / Clarity Library Admins publish to readers.
  # ACL edits publish with the rest of the draft.
  def publish?
    update?
  end

  def archive?
    update?
  end

  def unarchive?
    update?
  end

  # Explicit freshness re-verify — Owners only (not Clarity Library Admin alone).
  def reverify?
    return true if admin_bypass?
    return false unless viewing_teammate
    return false unless record&.organization_id
    return false unless same_organization_for_record?

    owner_editor?
  end

  def react?
    return true if admin_bypass?
    return false unless viewing_teammate
    return false unless record

    if record.persisted?
      show?
    else
      org_id = record.organization_id || record.organization&.id
      viewing_teammate.organization_id == org_id
    end
  end

  # Documents are archived, never destroyed.
  def destroy?
    false
  end

  # Open linking: anyone who can see the doc can manage its links (object visibility checked per link).
  def manage_links?
    edit?
  end

  # Album membership is a publish-gated filing choice.
  def manage_albums?
    publish?
  end

  # Legacy name used by older views/specs — same as manage_links?.
  def manage_assignment_links?
    manage_links?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless viewing_teammate

      person = viewing_teammate.person
      base = scope.unarchived
      return base if person.admin? || person.og_admin?

      org_docs = base.where(organization_id: viewing_teammate.organization_id)
      return org_docs if viewing_teammate.can_manage_clarity_library?

      org_docs.viewable_by(viewing_teammate)
    end
  end

  private

  def record_organization
    return record if record.is_a?(Organization)
    return record.organization if record.respond_to?(:organization)

    actual_organization
  end

  def same_organization?
    organization = record_organization
    return false unless organization

    viewing_teammate.organization_id == organization.id
  end

  def same_organization_for_record?
    viewing_teammate.organization_id == record.organization_id
  end

  def clarity_library_admin?
    viewing_teammate.can_manage_clarity_library?
  end

  def library_admin_sees_all?
    viewing_teammate&.person&.admin? ||
      viewing_teammate&.person&.og_admin? ||
      clarity_library_admin?
  end

  def owner_editor?
    owner = record.owner
    case owner
    when CompanyTeammate
      owner.id == viewing_teammate.id
    when Team
      owner.company_teammates.exists?(id: viewing_teammate.id)
    when Department, Organization
      # Group ownership at org/dept grain: Clarity Library Admins edit (and reassign).
      false
    else
      false
    end
  end
end
