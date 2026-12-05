# frozen_string_literal: true

module ClarityLibrary
  # Files documents into one album. Only documents the actor can publish change.
  class SyncAlbumDocuments
    def self.call(album:, document_ids:, publishable_ids:)
      new(album: album, document_ids: document_ids, publishable_ids: publishable_ids).call
    end

    def initialize(album:, document_ids:, publishable_ids:)
      @album = album
      @document_ids = Array(document_ids).map(&:to_i).uniq
      @publishable_ids = Array(publishable_ids).map(&:to_i).uniq
    end

    def call
      requested_ids = @document_ids & @publishable_ids
      current_ids = @album.clarity_album_documents.pluck(:document_id)
      current_publishable_ids = current_ids & @publishable_ids

      (requested_ids - current_ids).each do |document_id|
        @album.clarity_album_documents.create!(document_id: document_id)
      end

      @album.clarity_album_documents
            .where(document_id: current_publishable_ids - requested_ids)
            .find_each(&:destroy!)
    end
  end
end
