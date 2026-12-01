# frozen_string_literal: true

module ClarityLibrary
  module BlockNote
    # Build BlockNote initialContent from persisted Block rows.
    class Serialize
      def self.call(document)
        new(document).call
      end

      def initialize(document)
        @document = document
      end

      def call
        blocks = @document.blocks.to_a
        return default_empty if blocks.empty?

        blocks.filter_map { |block| block_to_bn(block) }
      end

      private

      def default_empty
        [
          {
            "type" => "paragraph",
            "content" => []
          }
        ]
      end

      def block_to_bn(block)
        bn = block.settings.is_a?(Hash) ? block.settings["bn"] : nil
        return bn.deep_stringify_keys if bn.is_a?(Hash)

        # Legacy text-only rows (pre-BlockNote).
        {
          "id" => block.uuid,
          "type" => "paragraph",
          "props" => {},
          "content" => plain_to_inline(block.content),
          "children" => []
        }
      end

      def plain_to_inline(text)
        return [] if text.blank?

        [{ "type" => "text", "text" => text.to_s, "styles" => {} }]
      end
    end
  end
end
