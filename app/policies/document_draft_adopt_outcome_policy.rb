# frozen_string_literal: true

class DocumentDraftAdoptOutcomePolicy < ApplicationPolicy
  def show?
    return false unless document_policy.show?
    return true if document_policy.publish?
    return false unless viewing_teammate

    record.author_teammate_id == viewing_teammate.id ||
      record.publisher_teammate_id == viewing_teammate.id
  end

  private

  def document_policy
    @document_policy ||= DocumentPolicy.new(pundit_user, record.document)
  end
end
