# frozen_string_literal: true

module Blocks
  module Registry
    BLOCK_NOTE_TYPES = %w[
      paragraph
      heading
      bulletListItem
      numberedListItem
      checkListItem
      codeBlock
      table
      image
      video
      audio
      file
      iframe
    ].freeze


    MAP = {
      "text" => Blocks::Text
    }.merge(BLOCK_NOTE_TYPES.index_with { Blocks::BlockNote }).freeze

    module_function

    def fetch(block_type)
      MAP.fetch(block_type.to_s) do
        raise KeyError, "Unknown block type: #{block_type.inspect}"
      end
    end

    def known_types
      MAP.keys
    end
  end
end
