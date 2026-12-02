# frozen_string_literal: true

# Private per-teammate WIP snapshot for a Clarity Library document.
# Autosave writes here; Publish copies onto published Document/Blocks.
class DocumentDraft < ApplicationRecord
  belongs_to :document
  belongs_to :company_teammate

  validates :base_published_at, presence: true
  validates :company_teammate_id, uniqueness: { scope: :document_id }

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
  def dirty?
    return true if title.present? && title != document.title
    return true if kind.present? && kind != document.kind
    return true if owner_key.present? && owner_key != document.owner_key_value

    normalize_blocks(blocks_array) != normalize_blocks(document.block_note_initial_content)
  end

  private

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

