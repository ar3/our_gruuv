# frozen_string_literal: true

module ClarityLibrary
  module BlockNote
    # Upsert a document's Block rows from a BlockNote document JSON array.
    # Matches on stable BlockNote ids (stored as block.uuid) so publish keeps
    # identity for future comments. Blocks missing from the payload are soft-discarded.
    class SyncBlocks
      TYPE_ALIASES = {
        "text" => "paragraph"
      }.freeze

      def self.call(document:, blocks_json:)
        new(document: document, blocks_json: blocks_json).call
      end

      def initialize(document:, blocks_json:)
        @document = document
        @blocks_json = blocks_json
      end

      def call
        blocks = parse_blocks
        ActiveRecord::Base.transaction do
          seen_uuids = []
          blocks.each_with_index do |bn_block, index|
            seen_uuids << upsert_block!(bn_block, index + 1)
          end

          @document.all_blocks.kept.where.not(uuid: seen_uuids).find_each do |block|
            block.update!(discarded_at: Time.current)
          end
        end
        @document.blocks.reload
      end

      private

      def parse_blocks
        raw =
          case @blocks_json
          when String
            JSON.parse(@blocks_json)
          when Array
            @blocks_json
          else
            []
          end
        raise ArgumentError, "blocks_json must be a JSON array" unless raw.is_a?(Array)

        raw
      rescue JSON::ParserError => e
        raise ArgumentError, "Invalid blocks_json: #{e.message}"
      end

      def upsert_block!(bn_block, position)
        bn_block = bn_block.deep_stringify_keys if bn_block.respond_to?(:deep_stringify_keys)
        bn_type = TYPE_ALIASES.fetch(bn_block["type"].to_s, bn_block["type"].to_s)
        bn_block = bn_block.merge("type" => bn_type.presence || "paragraph")
        uuid = bn_block["id"].presence || SecureRandom.uuid
        markdown = Markdown.from_block(bn_block)
        attrs = {
          uuid: uuid,
          block_type: bn_block["type"],
          position: position,
          content: markdown,
          settings: { "bn" => bn_block },
          discarded_at: nil
        }

        existing = @document.all_blocks.find_by(uuid: uuid)
        if existing
          existing.update!(attrs)
        else
          @document.all_blocks.create!(attrs)
        end
        uuid
      end
    end
  end
end
