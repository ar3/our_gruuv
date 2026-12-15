# frozen_string_literal: true

module Blocks
  module Registry
    # Keep in sync with BlockNote defaultBlockSpecs (+ custom iframe).
    # Missing types fail Block validation with "Block type is not included in the list".
    BLOCK_NOTE_TYPES = %w[
      paragraph
      heading
      bulletListItem
      numberedListItem
      checkListItem
      toggleListItem
      codeBlock
      table
      image
      video
      audio
      file
      quote
      divider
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
