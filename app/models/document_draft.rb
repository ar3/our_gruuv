# frozen_string_literal: true

# Per-teammate WIP snapshot for a Clarity Library document.
# Autosave writes here; Publish copies onto published Document/Blocks.
# `dirty` is persisted for index filters; kept in sync via before_validation.
class DocumentDraft < ApplicationRecord
  belongs_to :document
  belongs_to :company_teammate

  validates :base_published_at, presence: true
  validates :company_teammate_id, uniqueness: { scope: :document_id }

  before_validation :sync_dirty_flag

  scope :dirty_only, -> { where(dirty: true) }

  def blocks_array
    case blocks_json
    when Array
      blocks_json
    when String
      JSON.parse(blocks_json)
    else
      []
    end
  rescue JSON::ParserError
    []
  end

  def conflict_with_published?
    return false if document.published_at.blank? || base_published_at.blank?

    document.published_at.to_i != base_published_at.to_i
  end

  # True when this draft differs from the currently published document.
  # Prefer the persisted `dirty` column for queries; this recomputes.
  def differs_from_published?
    return true if title.present? && title != document.title
    return true if kind.present? && kind != document.kind
    return true if owner_key.present? && owner_key != document.owner_key_value
    return true if viewer_key.present? && viewer_key != document.viewer_key_value

    normalize_blocks(blocks_array) != normalize_blocks(document.block_note_initial_content)
  end

  # Back-compat alias used across controllers/views before the column existed.
  def dirty?
    has_attribute?(:dirty) ? dirty : differs_from_published?
  end

  def refresh_dirty_column!
    next_dirty = differs_from_published?
    return if dirty == next_dirty

    update_column(:dirty, next_dirty)
  end

  def self.refresh_dirty_for_document!(document)
    where(document_id: document.id).includes(:document, document: :blocks).find_each(&:refresh_dirty_column!)
  end

  private

  def sync_dirty_flag
    self.dirty = differs_from_published?
  end

  def normalize_blocks(raw)
    Array(raw).map do |block|
      block = block.deep_stringify_keys if block.respond_to?(:deep_stringify_keys)
      {
        "id" => block["id"].to_s,
        "type" => block["type"].to_s,
        "props" => block["props"].is_a?(Hash) ? block["props"] : {},
        "content" => block["content"],
        "children" => block["children"]
      }
    end
  end
end
