# frozen_string_literal: true

module AgentTools
  # Soft-archive or unarchive one Clarity document. Same permission as the app archive action.
  class ArchiveClarityDocument < Base
    def call(context:, path: nil, document_path: nil, archived: nil, **_ignored)
      return err("company teammate required", code: "validation_failed") if context.company_teammate.blank?
      return err("path is required", code: "validation_failed") if path.blank? && document_path.blank?
      return err("archived is required", code: "validation_failed") if archived.nil?

      document = RecordPaths.resolve_clarity_document(context, path: path, document_path: document_path)
      return err("document not found", code: "not_found") if document.nil?
      return err("document not in organization", code: "validation_failed") unless document.organization_id == context.organization.id

      archived_flag = ActiveModel::Type::Boolean.new.cast(archived)
      context.authorize!(document, archived_flag ? :archive? : :unarchive?)

      if archived_flag
        document.archive! unless document.archived?
      else
        document.unarchive! if document.archived?
      end

      ok(
        path: RecordPaths.clarity_document_path(context, document),
        title: document.title,
        archived: document.reload.archived?
      )
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    rescue ActiveRecord::RecordInvalid => e
      err(e.record.errors.full_messages.presence || e.message, code: "validation_failed")
    end
  end
end
