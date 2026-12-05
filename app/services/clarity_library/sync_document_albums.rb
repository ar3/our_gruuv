# frozen_string_literal: true

module ClarityLibrary
  class SyncDocumentAlbums
    def self.call(document:, album_ids:)
      new(document: document, album_ids: album_ids).call
    end

    def initialize(document:, album_ids:)
      @document = document
      @album_ids = Array(album_ids).map(&:to_i).uniq
    end

    def call
      allowed_ids = ClarityAlbum.active.for_organization(@document.organization).where(id: @album_ids).pluck(:id)
      current_ids = @document.clarity_album_documents.pluck(:clarity_album_id)

      (allowed_ids - current_ids).each do |album_id|
        @document.clarity_album_documents.create!(clarity_album_id: album_id)
      end

      @document.clarity_album_documents.where(clarity_album_id: current_ids - allowed_ids).find_each(&:destroy!)
    end
  end
end
