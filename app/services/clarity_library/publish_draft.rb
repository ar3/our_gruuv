# frozen_string_literal: true

module ClarityLibrary
  # Apply a teammate's DocumentDraft onto the published Document + Blocks.
  # Optional `decisions` selectively accepts/rejects changed fields and blocks.
  # Missing decisions default to accept.
  class PublishDraft
    Result = Struct.new(:ok, :document, :outcome, :conflict, :error, keyword_init: true)

    def self.call(document:, draft:, actor:, reverify: false, force: false, decisions: nil)
      new(
        document: document,
        draft: draft,
        actor: actor,
        reverify: reverify,
        force: force,
        decisions: decisions
      ).call
    end

    def initialize(document:, draft:, actor:, reverify: false, force: false, decisions: nil)
      @document = document
      @draft = draft
      @actor = actor
      @reverify = reverify
      @force = force
      @decisions = decisions
      @plan = ClarityLibrary::DraftAdoptPlan.call(document: document, draft: draft)
    end

    def call
      return Result.new(ok: false, document: @document, error: "Draft missing") if @draft.blank?
      if !@force && @draft.conflict_with_published?
        return Result.new(
          ok: false,
          document: @document,
          conflict: true,
          error: "Published content changed since this draft was started"
        )
      end

      outcome = nil
      ActiveRecord::Base.transaction do
        apply_metadata!
        merged_blocks = merge_blocks
        ClarityLibrary::BlockNote::SyncBlocks.call(
          document: @document,
          blocks_json: merged_blocks
        )
        rendered = ClarityLibrary::BlockNote::RenderHtml.from_blocks(merged_blocks)
        @document.rendered_html = rendered
        @document.published_at = Time.current
        @document.verified_at = Time.current if @reverify
        @document.blocks_json = nil
        @document.body = nil
        @document.save!
        @document.update_column(:rendered_html, rendered)

        outcome = DocumentDraftAdoptOutcome.create!(
          document: @document,
          author_teammate: @draft.company_teammate,
          publisher_teammate: @actor,
          decisions: outcome_payload,
          reverified: @reverify,
          published_at: @document.published_at
        )
        @draft.destroy!
      end

      document = @document.reload
      DocumentDraft.refresh_dirty_for_document!(document)
      Result.new(ok: true, document: document, outcome: outcome)
    rescue StandardError => e
      Result.new(ok: false, document: @document, error: e.message)
    end

    private

    def decision_for_field(key)
      normalize_decision(field_decisions[key.to_s])
    end

    def decision_for_block(uuid)
      normalize_decision(block_decisions[uuid.to_s])
    end

    def normalize_decision(value)
      value.to_s == "reject" ? "reject" : "accept"
    end

    def field_decisions
      raw = decisions_hash["fields"] || decisions_hash
      return {} unless raw.is_a?(Hash)

      # When top-level keys are title/kind/owner (legacy flat), use them.
      if raw.key?("title") || raw.key?("kind") || raw.key?("owner") || raw.key?("viewer") || raw.key?("blocks")
        raw.except("blocks").stringify_keys
      else
        raw.stringify_keys
      end
    end

    def block_decisions
      raw = decisions_hash["blocks"]
      return {} if raw.blank?
      return raw.stringify_keys if raw.is_a?(Hash)

      {}
    end

    def decisions_hash
      return {} if @decisions.blank?

      raw = @decisions.respond_to?(:to_unsafe_h) ? @decisions.to_unsafe_h : @decisions
      raw.is_a?(Hash) ? raw.deep_stringify_keys : {}
    end

    def apply_metadata!
      if field_changed?("title") && decision_for_field("title") == "accept"
        @document.title = @draft.title if @draft.title.present?
      end

      if field_changed?("kind") && decision_for_field("kind") == "accept"
        @document.kind = @draft.kind if @draft.kind.present?
      end

      if field_changed?("owner") && decision_for_field("owner") == "accept" && @draft.owner_key.present?
        @document.assign_owner_from_key!(@draft.owner_key)
      end

      if field_changed?("viewer") && decision_for_field("viewer") == "accept" && @draft.viewer_key.present?
        @document.assign_viewer_from_key!(@draft.viewer_key)
      end
    end

    def field_changed?(key)
      @plan.any? { |change| change.unit_type == "field" && change.key == key }
    end

    def merge_blocks
      published = normalize_list(@document.block_note_initial_content)
      draft = normalize_list(@draft.blocks_array)
      published_by_id = published.index_by { |b| b["id"] }
      draft_by_id = draft.index_by { |b| b["id"] }
      result = []

      draft.each do |block|
        id = block["id"]
        published_block = published_by_id[id]
        if published_block.nil?
          result << block if decision_for_block(id) == "accept"
        elsif published_block == block
          result << block
        elsif decision_for_block(id) == "accept"
          result << block
        else
          result << published_block
        end
      end

      published.each do |block|
        id = block["id"]
        next if draft_by_id[id]

        result << block if decision_for_block(id) == "reject"
      end

      result
    end

    def normalize_list(raw)
      Array(raw).map do |block|
        block = block.deep_stringify_keys if block.respond_to?(:deep_stringify_keys)
        {
          "id" => block["id"].to_s.presence || SecureRandom.uuid,
          "type" => block["type"].to_s,
          "props" => block["props"].is_a?(Hash) ? block["props"] : {},
          "content" => block["content"],
          "children" => block["children"]
        }
      end
    end

    def outcome_payload
      fields = {}
      blocks = []
      @plan.each do |change|
        if change.unit_type == "field"
          fields[change.key] = {
            "decision" => decision_for_field(change.key),
            "label" => change.label,
            "before" => change.before,
            "after" => change.after
          }
        else
          blocks << {
            "uuid" => change.block_uuid,
            "change_type" => change.change_type,
            "decision" => decision_for_block(change.block_uuid),
            "label" => change.label,
            "before" => change.before,
            "after" => change.after
          }
        end
      end
      { "fields" => fields, "blocks" => blocks }
    end
  end
end
