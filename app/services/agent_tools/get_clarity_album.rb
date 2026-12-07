# frozen_string_literal: true

module AgentTools
  # One album: children plus viewable documents. Hidden docs contribute a restricted count only.
  class GetClarityAlbum < Base
    def call(context:, path: nil, album_path: nil, **_ignored)
      context.authorize!(context.organization, :show?)
      return err("company teammate required", code: "validation_failed") if context.company_teammate.blank?
      return err("path is required", code: "validation_failed") if path.blank? && album_path.blank?

      album = RecordPaths.resolve_clarity_album(context, path: path, album_path: album_path)
      return err("album not found", code: "not_found") if album.nil?
      return err("album not in organization", code: "validation_failed") unless album.organization_id == context.organization.id
      return err("album is archived", code: "not_found") if album.archived?

      context.authorize!(album, :show?)

      child_albums = context.policy_scope(ClarityAlbum)
        .for_organization(context.organization)
        .where(parent_album_id: album.id)
        .ordered
      counts = ClarityLibrary::AlbumDocumentCounts.call(
        albums: [album] + child_albums.to_a,
        organization: context.organization,
        viewable_relation: context.policy_scope(Document)
      )

      descendant_ids = album.self_and_descendant_ids
      all_docs = Document.unarchived.for_organization(context.organization)
                         .joins(:clarity_album_documents)
                         .where(clarity_album_documents: { clarity_album_id: descendant_ids })
                         .distinct
      documents = context.policy_scope(Document).where(id: all_docs.select(:id)).ordered.includes(:owner, :clarity_albums)

      ok(
        album: ClarityAlbumSerializers.row(context, album, counts: counts).merge(
          children: child_albums.map { |child| ClarityAlbumSerializers.row(context, child, counts: counts) },
          documents: documents.map { |document| ClaritySerializers.list_row(context, document) }
        )
      )
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    end
  end
end
