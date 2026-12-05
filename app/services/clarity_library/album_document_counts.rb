# frozen_string_literal: true

module ClarityLibrary
  # Viewable vs restricted document counts per album, including descendants.
  class AlbumDocumentCounts
    def self.call(albums:, organization:, viewable_relation:)
      albums.each_with_object({}) do |album, hash|
        descendant_ids = album.self_and_descendant_ids
        all_docs = Document.unarchived.for_organization(organization)
                           .joins(:clarity_album_documents)
                           .where(clarity_album_documents: { clarity_album_id: descendant_ids })
                           .distinct
        viewable_count = viewable_relation.where(id: all_docs.select(:id)).count
        hash[album.id] = {
          viewable_count: viewable_count,
          restricted_count: all_docs.count - viewable_count
        }
      end
    end
  end
end
