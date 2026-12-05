# frozen_string_literal: true

# Restricted Clarity docs stay on the URL with a 403 page (no title/owner/body).
# Unauthenticated visitors on a restricted URL log in first.
module ClarityLibraryDocumentGate
  extend ActiveSupport::Concern

  private

  def gate_clarity_document_access!
    return if @document.blank?
    return if policy(@document).show?

    skip_authorization
    if current_person.blank? && current_company_teammate.blank?
      redirect_unauthenticated_to_login!
      return
    end

    render "organizations/clarity_documents/access_denied",
           status: :forbidden,
           layout: determine_layout
  end
end
