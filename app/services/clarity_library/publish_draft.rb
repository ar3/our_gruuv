# frozen_string_literal: true

module ClarityLibrary
  # Apply a teammate's DocumentDraft onto the published Document + Blocks.
  class PublishDraft
    Result = Struct.new(:ok, :document, :conflict, :error, keyword_init: true)

    def self.call(document:, draft:, actor:, reverify: false, force: false)
      new(document: document, draft: draft, actor: actor, reverify: reverify, force: force).call
    end

    def initialize(document:, draft:, actor:, reverify: false, force: false)
      @document = document
      @draft = draft
      @actor = actor
      @reverify = reverify
      @force = force
    end

    def call
      return Result.new(ok: false, document: @document, error: "Draft missing") if @draft.blank?
      return Result.new(ok: false, document: @document, conflict: true, error: "Published content changed since this draft was started") if !@force && @draft.conflict_with_published?

      ActiveRecord::Base.transaction do
        apply_metadata!
        ClarityLibrary::BlockNote::SyncBlocks.call(
          document: @document,
          blocks_json: @draft.blocks_json
        )
        @document.rendered_html = @draft.rendered_html
        @document.published_at = Time.current
        @document.verified_at = Time.current if @reverify
        # Avoid after_save hooks replaying stale body/blocks_json over the published sync.
        @document.blocks_json = nil
        @document.body = nil
        @document.save!
        @document.update_column(:rendered_html, @draft.rendered_html.to_s) if @draft.rendered_html.present?
        @draft.destroy!
      end

      document = @document.reload
      DocumentDraft.refresh_dirty_for_document!(document)
      Result.new(ok: true, document: document)
    rescue StandardError => e
      Result.new(ok: false, document: @document, error: e.message)
    end

    private

    def apply_metadata!
      @document.title = @draft.title if @draft.title.present?
      @document.kind = @draft.kind if @draft.kind.present?
      return if @draft.owner_key.blank?

      @document.assign_owner_from_key!(@draft.owner_key)
    end
  end
end
