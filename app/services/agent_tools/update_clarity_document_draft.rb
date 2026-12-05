# frozen_string_literal: true

module AgentTools
  # Autosaves the caller's private DocumentDraft. Never publishes or touches published blocks.
  class UpdateClarityDocumentDraft < Base
    include Rails.application.routes.url_helpers

    def call(
      context:,
      path: nil,
      document_path: nil,
      title: nil,
      kind: nil,
      owner_path: nil,
      owner_key: nil,
      viewer_key: nil,
      blocks: nil,
      **_ignored
    )
      return err("company teammate required", code: "validation_failed") if context.company_teammate.blank?

      document = RecordPaths.resolve_clarity_document(context, path: path, document_path: document_path)
      return err("path is required", code: "validation_failed") if path.blank? && document_path.blank?
      return err("document not found", code: "not_found") if document.nil?
      return err("document not in organization", code: "validation_failed") unless document.organization_id == context.organization.id
      return err("document is archived", code: "not_found") if document.archived?

      context.authorize!(document, :edit?)

      if kind.present? && !Document::KINDS.include?(kind.to_s)
        return err("unknown kind", code: "validation_failed")
      end

      attributes = {}
      attributes[:title] = title.to_s.strip if title.present?
      attributes[:kind] = kind.to_s if kind.present?
      if owner_key.present? || owner_path.present?
        attributes[:owner_key] = resolve_owner_key(context, owner_key: owner_key, owner_path: owner_path)
      end
      attributes[:viewer_key] = viewer_key.to_s if viewer_key.present?

      if blocks.present? || blocks == []
        normalized = ClarityLibrary::BlockNote::NormalizeDraftBlocks.call(blocks)
        attributes[:blocks_json] = normalized
        attributes[:rendered_html] = ClarityLibrary::BlockNote::RenderHtml.from_blocks(normalized)
      end

      return err("no draft fields provided", code: "validation_failed") if attributes.empty?

      seed_missing_fields!(document, context.company_teammate, attributes)
      result = ClarityLibrary::AutosaveDraft.call(
        document: document,
        teammate: context.company_teammate,
        attributes: attributes
      )
      return err(result.error.presence || "could not save draft", code: "validation_failed") unless result.ok

      document.reload
      ok(
        path: RecordPaths.clarity_document_path(context, document),
        redirect_path: edit_organization_clarity_document_path(context.organization, document),
        draft: true,
        published: false,
        dirty: result.draft.dirty?,
        document: ClaritySerializers.document(context, document, teammate: context.company_teammate)
      )
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    rescue ArgumentError => e
      err(e.message, code: "validation_failed")
    end

    private

    def resolve_owner_key(context, owner_key:, owner_path:)
      return owner_key.to_s if owner_key.present?

      owner = RecordPaths.resolve_goal_owner(context, path: owner_path)
      raise ArgumentError, "owner not found" if owner.nil?

      "#{owner[:type]}_#{owner[:id]}"
    end

    def seed_missing_fields!(document, teammate, attributes)
      draft = document.document_drafts.find_by(company_teammate: teammate)
      source_blocks = draft&.blocks_array.presence || document.block_note_initial_content
      attributes[:title] = draft&.title.presence || document.title unless attributes.key?(:title)
      attributes[:kind] = draft&.kind.presence || document.kind unless attributes.key?(:kind)
      attributes[:owner_key] = draft&.owner_key.presence || document.owner_key_value unless attributes.key?(:owner_key)
      attributes[:viewer_key] = draft&.viewer_key.presence || document.viewer_key_value unless attributes.key?(:viewer_key)
      unless attributes.key?(:blocks_json)
        attributes[:blocks_json] = source_blocks
        attributes[:rendered_html] = draft&.rendered_html.presence || document.rendered_html
      end
    end
  end
end
