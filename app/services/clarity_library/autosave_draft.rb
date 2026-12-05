# frozen_string_literal: true

module ClarityLibrary
  # Upsert the current teammate's private draft snapshot (never touches published blocks).
  class AutosaveDraft
    Result = Struct.new(:ok, :draft, :error, keyword_init: true)

    def self.call(document:, teammate:, attributes:)
      new(document: document, teammate: teammate, attributes: attributes).call
    end

    def initialize(document:, teammate:, attributes:)
      @document = document
      @teammate = teammate
      @attributes = attributes || {}
    end

    def call
      draft = DocumentDraft.find_or_initialize_by(
        document: @document,
        company_teammate: @teammate
      )

      if draft.new_record?
        draft.base_published_at = @document.published_at || @document.updated_at || Time.current
      end

      draft.title = @attributes[:title] if @attributes.key?(:title)
      draft.kind = @attributes[:kind] if @attributes.key?(:kind)
      draft.owner_key = @attributes[:owner_key] if @attributes.key?(:owner_key)
      draft.viewer_key = @attributes[:viewer_key] if @attributes.key?(:viewer_key)
      draft.blocks_json = parse_blocks(@attributes[:blocks_json]) if @attributes.key?(:blocks_json)
      draft.rendered_html = @attributes[:rendered_html] if @attributes.key?(:rendered_html)

      draft.title = @document.title if draft.title.blank?
      draft.kind = @document.kind if draft.kind.blank?
      draft.owner_key = @document.owner_key_value if draft.owner_key.blank?
      draft.viewer_key = @document.viewer_key_value if draft.viewer_key.blank?
      draft.blocks_json = @document.block_note_initial_content if draft.blocks_json.blank?

      draft.save!
      Result.new(ok: true, draft: draft)
    rescue StandardError => e
      Result.new(ok: false, draft: draft, error: e.message)
    end

    private

    def parse_blocks(raw)
      case raw
      when Array
        raw
      when String
        JSON.parse(raw)
      else
        []
      end
    rescue JSON::ParserError
      []
    end
  end
end
