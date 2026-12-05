# frozen_string_literal: true

class ClarityAlbum < ApplicationRecord
  has_paper_trail

  belongs_to :organization
  belongs_to :parent_album, class_name: "ClarityAlbum", optional: true
  has_many :child_albums, class_name: "ClarityAlbum", foreign_key: :parent_album_id, dependent: :destroy, inverse_of: :parent_album
  has_many :clarity_album_documents, dependent: :destroy, inverse_of: :clarity_album
  has_many :documents, through: :clarity_album_documents

  validates :name, presence: true
  validate :parent_belongs_to_same_organization
  validate :parent_is_not_self_or_descendant

  after_commit :refresh_member_document_search_indexes, on: [:update]

  scope :for_organization, ->(organization) { where(organization: organization) }
  scope :active, -> { where(deleted_at: nil) }
  scope :archived, -> { where.not(deleted_at: nil) }
  scope :ordered, -> { order(:name) }
  scope :roots, -> { where(parent_album_id: nil) }

  def archived?
    deleted_at.present?
  end

  def archive!
    update!(deleted_at: Time.current)
  end

  def ancestry_depth
    parent_album ? parent_album.ancestry_depth + 1 : 0
  end

  def descendants
    child_albums.active.flat_map { |child| [child] + child.descendants }
  end

  def self_and_descendants
    [self] + descendants
  end

  def self_and_descendant_ids
    self_and_descendants.map(&:id)
  end

  def display_name
    parent_album ? "#{parent_album.display_name} > #{name}" : name
  end

  def archive_blocked?
    documents.unarchived.exists? || child_albums.active.exists?
  end

  private

  def refresh_member_document_search_indexes
    return unless saved_change_to_name? || saved_change_to_deleted_at?

    documents.find_each(&:update_pg_search_document)
  end

  def parent_belongs_to_same_organization
    return if parent_album.blank?
    return if parent_album.organization_id == organization_id

    errors.add(:parent_album, "must belong to the same organization")
  end

  def parent_is_not_self_or_descendant
    return if parent_album.blank?
    return unless persisted?
    return unless parent_album_id == id || descendant_parent?

    errors.add(:parent_album, "cannot be this album or one of its children")
  end

  def descendant_parent?
    return false unless persisted?

    descendants.map(&:id).include?(parent_album_id)
  end
end
