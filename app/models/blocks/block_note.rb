# frozen_string_literal: true

module Blocks
  # Renders/persists content that originated from the BlockNote editor.
  class BlockNote < Base
    def self.block_type
      "paragraph"
    end

    def to_markdown
      bn = block.settings.is_a?(Hash) ? block.settings["bn"] : nil
      return ClarityLibrary::BlockNote::Markdown.from_block(bn) if bn.is_a?(Hash)

      block.content.to_s
    end
  end
end
