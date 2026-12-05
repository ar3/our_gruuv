# frozen_string_literal: true

module AgentTools
  # Adds a DocumentLink when the caller can see both the doc and the object. Never unlinks.
  class AddClarityDocumentLink < Base
    include Rails.application.routes.url_helpers

    def call(context:, path: nil, document_path: nil, link_path: nil, **_ignored)
      return err("company teammate required", code: "validation_failed") if context.company_teammate.blank?
      return err("path is required", code: "validation_failed") if path.blank? && document_path.blank?
      return err("link_path is required", code: "validation_failed") if link_path.blank?

      document = RecordPaths.resolve_clarity_document(context, path: path, document_path: document_path)
      return err("document not found", code: "not_found") if document.nil?
      return err("document not in organization", code: "validation_failed") unless document.organization_id == context.organization.id
      return err("document is archived", code: "not_found") if document.archived?

      context.authorize!(document, :show?)

      linkable = RecordPaths.resolve_linkable(context, path: link_path)
      return err("linked object not found", code: "not_found") if linkable.nil?

      link = document.document_links.find_or_initialize_by(linkable: linkable)
      context.authorize!(link, :create?)
      link.save!

      ok(
        path: RecordPaths.clarity_document_path(context, document),
        redirect_path: organization_clarity_document_path(context.organization, document),
        linked: {
          type: link.linkable_type,
          name: ClaritySerializers.linked_name(linkable),
          path: RecordPaths.path_for_linkable(context, linkable)
        }
      )
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    rescue ActiveRecord::RecordInvalid => e
      err(e.record.errors.full_messages.presence || e.message, code: "validation_failed")
    end
  end
end
