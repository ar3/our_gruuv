# frozen_string_literal: true

class DocumentLinkPolicy < ApplicationPolicy
  def show?
    DocumentPolicy.new(pundit_user, record.document).show?
  end

  # Open linking: see the doc and see the object.
  def create?
    return true if admin_bypass?
    return false unless viewing_teammate
    return false unless record&.document && record&.linkable

    DocumentPolicy.new(pundit_user, record.document).show? &&
      linkable_visible?
  end

  def destroy?
    create?
  end

  def manage?
    create?
  end

  private

  def linkable_visible?
    linkable = record.linkable
    if linkable.is_a?(CompanyTeammate)
      CompanyTeammatePolicy.new(pundit_user, linkable).internal?
    else
      Pundit.policy(pundit_user, linkable)&.show?
    end
  end
end
