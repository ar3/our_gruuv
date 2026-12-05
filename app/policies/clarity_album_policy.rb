# frozen_string_literal: true

class ClarityAlbumPolicy < ApplicationPolicy
  def index?
    return true if admin_bypass?
    return false unless viewing_teammate

    same_organization?
  end

  def show?
    return true if admin_bypass?
    return false unless viewing_teammate
    return false unless record&.organization_id

    same_organization_for_record?
  end

  def create?
    return true if admin_bypass?
    return false unless viewing_teammate

    same_organization?
  end

  def new?
    create?
  end

  def update?
    return true if admin_bypass?
    return false unless viewing_teammate
    return false unless record&.organization_id

    same_organization_for_record?
  end

  def edit?
    update?
  end

  def manage_documents?
    show?
  end

  def archive?
    return true if admin_bypass?
    return false unless viewing_teammate
    return false unless record&.organization_id
    return false unless same_organization_for_record?

    viewing_teammate.can_manage_clarity_library?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless viewing_teammate

      person = viewing_teammate.person
      base = scope.active
      return base if person.admin? || person.og_admin?

      base.where(organization_id: viewing_teammate.organization_id)
    end
  end

  private

  def record_organization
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
end
