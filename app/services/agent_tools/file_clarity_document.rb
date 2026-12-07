# frozen_string_literal: true

module AgentTools
  # File or unfile one document in one album. Same publish gate as the app.
  class FileClarityDocument < Base
    def call(context:, path: nil, document_path: nil, album_path:, filed: true, **_ignored)
      return err("company teammate required", code: "validation_failed") if context.company_teammate.blank?
      return err("path is required", code: "validation_failed") if path.blank? && document_path.blank?
      return err("album_path is required", code: "validation_failed") if album_path.blank?

      document = RecordPaths.resolve_clarity_document(context, path: path, document_path: document_path)
      return err("document not found", code: "not_found") if document.nil?
      return err("document not in organization", code: "validation_failed") unless document.organization_id == context.organization.id
      return err("document is archived", code: "not_found") if document.archived?

      album = RecordPaths.resolve_clarity_album(context, album_path: album_path)
      return err("album not found", code: "not_found") if album.nil?
      return err("album not in organization", code: "validation_failed") unless album.organization_id == context.organization.id
      return err("album is archived", code: "validation_failed") if album.archived?

      context.authorize!(document, :show?)
      context.authorize!(album, :show?)
      context.authorize!(document, :manage_albums?)

      filed_flag = ActiveModel::Type::Boolean.new.cast(filed)
      filed_flag = true if filed.nil?

      if filed_flag
        document.clarity_album_documents.find_or_create_by!(clarity_album: album)
      else
        document.clarity_album_documents.where(clarity_album: album).find_each(&:destroy!)
      end

      ok(
        path: RecordPaths.clarity_document_path(context, document),
        album_path: RecordPaths.clarity_album_path(context, album),
        filed: filed_flag,
        albums: ClaritySerializers.album_rows(context, document.reload)
      )
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    rescue ActiveRecord::RecordInvalid => e
      err(e.record.errors.full_messages.presence || e.message, code: "validation_failed")
    end
  end
end
