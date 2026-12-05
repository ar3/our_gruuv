# frozen_string_literal: true

class ClarityAlbumDocument < ApplicationRecord
  has_paper_trail

  belongs_to :clarity_album
  belongs_to :document

  after_commit :refresh_document_search_index

  validates :document_id, uniqueness: { scope: :clarity_album_id }
  validate :same_organization

  private

  def refresh_document_search_index
    document&.update_pg_search_document
  end

  def same_organization
    return if clarity_album.blank? || document.blank?
    return if clarity_album.organization_id == document.organization_id

    errors.add(:document, "must belong to the same organization as the album")
  end
end
