# frozen_string_literal: true

module AgentTools
  # One Clarity doc the caller can see. Published markdown + blocks; caller's own dirty draft only.
  class GetClarityDocument < Base
    def call(context:, path: nil, document_path: nil, document_id: nil, **_ignored)
      context.authorize!(context.organization, :show?)
      if path.blank? && document_path.blank? && document_id.blank?
        return err("path is required", code: "validation_failed")
      end

      document = RecordPaths.resolve_clarity_document(
        context,
        path: path,
        document_path: document_path,
        document_id: document_id
      )
      return err("document not found", code: "not_found") if document.nil?
      return err("document not in organization", code: "validation_failed") unless document.organization_id == context.organization.id
      return err("document is archived", code: "not_found") if document.archived?

      context.authorize!(document, :show?)

      document = Document.includes(:owner, :clarity_albums, :blocks, document_links: :linkable).find(document.id)
      ok(document: ClaritySerializers.document(context, document, teammate: context.company_teammate))
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    end
  end
end
