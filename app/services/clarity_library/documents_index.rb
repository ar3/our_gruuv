# frozen_string_literal: true

module ClarityLibrary
  # Thin index query for OG Clarity Library List (view style, filters, spotlight).
  class DocumentsIndex
    VIEW_STYLES = %w[list drafts].freeze
    DRAFT_FILTERS = %w[all publishable].freeze
    SPOTLIGHTS = %w[none drafts].freeze

    Result = Struct.new(
      :documents,
      :view_style,
      :draft_filter,
      :selected_kinds,
      :spotlight,
      :spotlight_stats,
      keyword_init: true
    )

    def self.call(organization:, teammate:, params:, relation:)
      new(organization: organization, teammate: teammate, params: params, relation: relation).call
    end

    def self.normalize_kinds(raw)
      values =
        case raw
        when Array
          raw
        when String
          raw.split(",")
        else
          Array(raw)
        end
      values.flatten.map(&:to_s).map(&:strip).reject(&:blank?) & Document::KINDS
    end

    def initialize(organization:, teammate:, params:, relation:)
      @organization = organization
      @teammate = teammate
      @params = params
      @relation = relation
    end

    def call
      view_style = normalize(@params[:view], VIEW_STYLES, "list")
      draft_filter = normalize(@params[:drafts], DRAFT_FILTERS, "all")
      # Spotlight is display-only: choosing it must not change which docs are listed.
      # In-spotlight links (or Customize View) may set drafts/kinds filters explicitly.
      spotlight = normalize(@params[:spotlight], SPOTLIGHTS, "none")
      selected_kinds = self.class.normalize_kinds(@params[:kinds])

      docs = @relation.for_organization(@organization).ordered
      docs = docs.publishable_by(@teammate).with_dirty_drafts if draft_filter == "publishable"
      docs = docs.where(kind: selected_kinds) if selected_kinds.any?

      docs = docs.includes(:owner, :viewer, :blocks)
      docs = docs.includes(document_drafts: { company_teammate: :person }) if view_style == "drafts" || spotlight == "drafts"

      Result.new(
        documents: docs,
        view_style: view_style,
        draft_filter: draft_filter,
        selected_kinds: selected_kinds,
        spotlight: spotlight,
        spotlight_stats: (spotlight == "drafts") ? build_spotlight_stats : nil
      )
    end

    private

    def normalize(value, allowed, default)
      text = value.to_s
      allowed.include?(text) ? text : default
    end

    def build_spotlight_stats
      base = @relation.for_organization(@organization)
      publishable = base.publishable_by(@teammate)
      {
        docs_with_dirty_drafts: base.with_dirty_drafts.count,
        publishable_docs_with_dirty_drafts: publishable.with_dirty_drafts.count,
        dirty_drafts_on_publishable_docs: DocumentDraft.dirty_only
          .where(document_id: publishable.select(:id))
          .count
      }
    end
  end
end
