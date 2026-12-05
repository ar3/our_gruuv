# frozen_string_literal: true

class DocumentDraftPolicy < ApplicationPolicy
  def review?
    return false unless document_policy.show?
    return true if document_policy.publish?
    return false unless viewing_teammate

    record.company_teammate_id == viewing_teammate.id
  end

  def publish?
    document_policy.publish?
  end

  # Phase 7: only the draft author can discard. Owner reject lands in Phase 8.
  def discard?
    return false unless document_policy.show?
    return false unless viewing_teammate

    record.company_teammate_id == viewing_teammate.id
  end

  private

  def document_policy
    @document_policy ||= DocumentPolicy.new(pundit_user, record.document)
  end
end
