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
      Pundit.policy(pundit_user, record.linkable).show?
  end

  def destroy?
    create?
  end

  def manage?
    create?
  end
end
