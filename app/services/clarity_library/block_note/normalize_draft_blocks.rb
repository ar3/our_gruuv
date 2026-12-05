# frozen_string_literal: true

module ClarityLibrary
  module BlockNote
    # Validates MCP / draft BlockNote JSON. Markdown is a read format only.
    class NormalizeDraftBlocks
      ALLOWED_TYPES = (Blocks::Registry::BLOCK_NOTE_TYPES + ["text"]).freeze

      def self.call(raw)
        new(raw).call
      end

      def initialize(raw)
        @raw = raw
      end

      def call
        blocks = parse(@raw)
        raise ArgumentError, "blocks must be a BlockNote JSON array" unless blocks.is_a?(Array)
        raise ArgumentError, "blocks must include at least one BlockNote block" if blocks.empty?

        blocks.map { |block| normalize_block(block) }
      end

      private

      def parse(raw)
        case raw
        when Array
          raw
        when String
          JSON.parse(raw)
        else
          raw
        end
      rescue JSON::ParserError
        raise ArgumentError, "blocks must be a BlockNote JSON array"
      end

      def normalize_block(block)
        raise ArgumentError, "each block must be a BlockNote object" unless block.is_a?(Hash)

        block = block.deep_stringify_keys
        type = block["type"].to_s
        type = "paragraph" if type == "text"
        raise ArgumentError, "unknown block type: #{block['type'].inspect}" unless ALLOWED_TYPES.include?(block["type"].to_s) || type == "paragraph"

        {
          "id" => block["id"].to_s.presence || SecureRandom.uuid,
          "type" => type.presence || "paragraph",
          "props" => block["props"].is_a?(Hash) ? block["props"].deep_stringify_keys : {},
          "content" => block["content"],
          "children" => Array(block["children"]).map { |child| normalize_block(child) }
        }
      end
    end
  end
end
