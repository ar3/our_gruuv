# frozen_string_literal: true

module AgentTools
  # Org album tree. Names are visible to teammates; document titles stay viewable-only.
  class ListClarityAlbums < Base
    def call(context:, **_ignored)
      context.authorize!(context.organization, :show?)
      teammate = context.company_teammate
      return err("company teammate required", code: "validation_failed") if teammate.blank?

      albums = context.policy_scope(ClarityAlbum).for_organization(context.organization).ordered.includes(:parent_album)
      counts = ClarityLibrary::AlbumDocumentCounts.call(
        albums: albums,
        organization: context.organization,
        viewable_relation: context.policy_scope(Document)
      )
      tree = ClarityLibrary::AlbumTree.build(albums)
      ok(albums: ClarityAlbumSerializers.tree(context, tree, counts: counts))
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    end
  end
end
