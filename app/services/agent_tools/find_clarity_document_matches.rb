# frozen_string_literal: true

module AgentTools
  # Duplicate / source find for Clarity docs. Viewable matches only.
  # Hidden source hits warn without title, path, or content.
  class FindClarityDocumentMatches < Base
    DEFAULT_LIMIT = 20
    SOURCE_CLAIMED_WARNING = "This source is already claimed in the organization."

    def call(
      context:,
      source_system: nil,
      source_id: nil,
      source_url: nil,
      title: nil,
      body: nil,
      limit: DEFAULT_LIMIT,
      **_ignored
    )
      context.authorize!(context.organization, :show?)
      teammate = context.company_teammate
      return err("company teammate required", code: "validation_failed") if teammate.blank?

      system = Document.normalize_source_system(source_system)
      sid = Document.normalize_source_id(source_id)
      url = Document.normalize_source_url(source_url)
      title_q = title.to_s.strip.presence
      body_q = body.to_s.strip.presence
      if system.blank? && sid.blank? && url.blank? && title_q.blank? && body_q.blank?
        return err("provide source_system/source_id, source_url, title, or body", code: "validation_failed")
      end

      matches = {}
      source_claimed = false
      source_claimed_inaccessible = false

      source_candidates(context, system: system, sid: sid, url: url).each do |document|
        reasons = source_reasons(document, system: system, sid: sid, url: url)
        next if reasons.empty?

        source_claimed = true
        if viewable?(context, document)
          add_match!(matches, context, document, teammate, reasons)
        else
          source_claimed_inaccessible = true
        end
      end

      if title_q.present? || body_q.present?
        viewable_documents(context).each do |document|
          reasons = content_reasons(document, teammate, title_q: title_q, body_q: body_q)
          next if reasons.empty?

          add_match!(matches, context, document, teammate, reasons)
        end
      end

      rows = matches.values.sort_by { |row| [-row[:score], row[:title].to_s.downcase] }
      limit_n = limit.to_i
      limit_n = DEFAULT_LIMIT if limit_n <= 0
      rows = rows.first(limit_n)

      payload = {
        matches: rows,
        source_claimed: source_claimed,
        source_claimed_inaccessible: source_claimed_inaccessible
      }
      payload[:warning] = SOURCE_CLAIMED_WARNING if source_claimed_inaccessible
      ok(payload)
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    end

    private

    def source_candidates(context, system:, sid:, url:)
      relation = Document.for_organization(context.organization)
      clauses = []
      values = {}
      if system.present? && sid.present?
        clauses << "(source_system = :system AND source_id = :sid)"
        values[:system] = system
        values[:sid] = sid
      end
      if url.present?
        clauses << "source_url = :url"
        values[:url] = url
      end
      return [] if clauses.empty?

      relation.where(clauses.join(" OR "), values).includes(:blocks, :document_drafts)
    end

    def source_reasons(document, system:, sid:, url:)
      reasons = []
      if system.present? && sid.present? && document.source_system == system && document.source_id == sid
        reasons << "source_id"
      end
      reasons << "source_url" if url.present? && document.source_url == url
      reasons
    end

    def viewable_documents(context)
      context.policy_scope(Document)
        .for_organization(context.organization)
        .unarchived
        .includes(:blocks, :document_drafts)
        .select { |document| viewable?(context, document) }
    end

    def viewable?(context, document)
      DocumentPolicy.new(context.pundit_user, document).show?
    end

    def content_reasons(document, teammate, title_q:, body_q:)
      reasons = []
      titles = [document.title]
      bodies = [published_text(document)]
      draft = document.document_drafts.find { |row| row.company_teammate_id == teammate.id }
      if draft&.dirty?
        titles << draft.title
        bodies << draft_text(draft)
      end

      if title_q.present?
        needle = title_q.downcase
        titles.compact.each do |value|
          hay = value.to_s.downcase
          if hay == needle
            reasons << "exact_title"
          elsif hay.include?(needle) || needle.include?(hay)
            reasons << "similar_title"
          end
        end
      end

      if body_q.present?
        needle = body_q.downcase
        bodies.compact.each do |value|
          hay = value.to_s.downcase
          reasons << "body_overlap" if hay.include?(needle) || needle.include?(hay.truncate(160).downcase)
        end
      end

      reasons.uniq
    end

    def published_text(document)
      document.blocks.map { |block| block.to_markdown.to_s }.join(" ")
    end

    def draft_text(draft)
      ClarityLibrary::BlockNote::Markdown.from_blocks(draft.blocks_array)
    end

    def add_match!(matches, context, document, teammate, reasons)
      row = matches[document.id] || build_row(context, document, teammate)
      row[:reasons] = (row[:reasons] + reasons).uniq
      row[:score] = score_for(row[:reasons])
      matches[document.id] = row
    end

    def build_row(context, document, teammate)
      snippet_source = published_text(document)
      draft = document.document_drafts.find { |row| row.company_teammate_id == teammate.id }
      snippet_source = draft_text(draft) if draft&.dirty? && snippet_source.blank?

      {
        title: document.title,
        path: RecordPaths.clarity_document_path(context, document),
        archived: document.archived?,
        source_system: document.source_system,
        source_id: document.source_id,
        source_url: document.source_url,
        snippet: snippet_source.to_s.squish.truncate(160).presence,
        reasons: [],
        score: 0
      }
    end

    def score_for(reasons)
      weights = {
        "source_id" => 100,
        "source_url" => 90,
        "exact_title" => 70,
        "similar_title" => 40,
        "body_overlap" => 30
      }
      reasons.sum { |reason| weights[reason].to_i }
    end
  end
end
