# frozen_string_literal: true

module ClarityLibrary
  # Thin index query for OG Clarity Library List (view style, filters, spotlight).
  class DocumentsIndex
    VIEW_STYLES = %w[quick_view list drafts albums].freeze
    DEFAULT_VIEW_STYLE = "quick_view"
    DRAFT_FILTERS = %w[all publishable].freeze
    RELEVANT_FILTERS = %w[all me].freeze
    SORT_OPTIONS = [["Name", "name"]].freeze
    DEFAULT_SORT = "name"
    SPOTLIGHTS = %w[none drafts unfiled albums].freeze

    Result = Struct.new(
      :documents,
      :view_style,
      :draft_filter,
      :relevant_filter,
      :sort,
      :selected_kinds,
      :spotlight,
      :spotlight_stats,
      :album_filter,
      :unfiled_filter,
      :selected_document_id,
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
      view_style = normalize(@params[:view], VIEW_STYLES, DEFAULT_VIEW_STYLE)
      draft_filter = normalize(@params[:drafts], DRAFT_FILTERS, "all")
      relevant_filter = normalize(@params[:relevant], RELEVANT_FILTERS, "all")
      sort = normalize(@params[:sort], SORT_OPTIONS.map(&:last), DEFAULT_SORT)
      # Spotlight is display-only: choosing it must not change which docs are listed.
      # In-spotlight links (or Customize View) may set drafts/kinds filters explicitly.
      spotlight = normalize(@params[:spotlight], SPOTLIGHTS, "none")
      selected_kinds = self.class.normalize_kinds(@params[:kinds])
      album_filter = @params[:album_id].presence
      unfiled_filter = @params[:unfiled].to_s == "1"
      selected_document_id = @params[:doc].presence

      docs = @relation.for_organization(@organization).ordered
      docs = docs.publishable_by(@teammate).with_dirty_drafts if draft_filter == "publishable"
      docs = RelevantToMeFilter.apply(docs, teammate: @teammate) if relevant_filter == "me"
      docs = docs.where(kind: selected_kinds) if selected_kinds.any?
      docs = filter_by_album(docs, album_filter) if album_filter.present?
      docs = docs.where.missing(:clarity_album_documents) if unfiled_filter

      # Quick View lists titles only; bodies load for the selected document.
      if view_style == "quick_view"
        docs = docs.includes(:clarity_albums, :document_reactions)
      else
        docs = docs.includes(:owner, :viewer, :blocks, :clarity_albums)
      end
      docs = docs.includes(document_drafts: { company_teammate: :person }) if view_style == "drafts" || spotlight == "drafts"

      Result.new(
        documents: docs,
        view_style: view_style,
        draft_filter: draft_filter,
        relevant_filter: relevant_filter,
        sort: sort,
        selected_kinds: selected_kinds,
        spotlight: spotlight,
        spotlight_stats: spotlight_stats_for(spotlight),
        album_filter: album_filter,
        unfiled_filter: unfiled_filter,
        selected_document_id: selected_document_id
      )
    end

    private

    def normalize(value, allowed, default)
      text = value.to_s
      allowed.include?(text) ? text : default
    end

    def filter_by_album(docs, album_id)
      album = ClarityAlbum.active.for_organization(@organization).find_by(id: album_id)
      return docs.none unless album

      docs.joins(:clarity_album_documents)
          .where(clarity_album_documents: { clarity_album_id: album.self_and_descendant_ids })
          .distinct
    end

    def spotlight_stats_for(spotlight)
      case spotlight
      when "drafts" then build_draft_spotlight_stats
      when "unfiled" then build_unfiled_spotlight_stats
      when "albums" then build_album_spotlight_stats
      end
    end

    def build_draft_spotlight_stats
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

    def build_unfiled_spotlight_stats
      base = @relation.for_organization(@organization)
      {
        unfiled_docs: base.where.missing(:clarity_album_documents).count,
        filed_docs: base.joins(:clarity_album_documents).distinct.count
      }
    end

    def build_album_spotlight_stats
      albums = ClarityAlbum.active.for_organization(@organization)
      base = @relation.for_organization(@organization)
      {
        album_count: albums.count,
        docs_in_albums: base.joins(:clarity_album_documents).distinct.count,
        unfiled_docs: base.where.missing(:clarity_album_documents).count
      }
    end
  end
end
