# frozen_string_literal: true

module ClarityLibrary
  class HealthOverview
    Row = Struct.new(:document, :result, keyword_init: true)

    def initialize(organization:, documents: nil)
      @organization = organization
      @documents = documents
    end

    def call
      docs = (@documents || Document.unarchived.for_organization(@organization))
               .for_organization(@organization)
               .ordered.includes(:owner, :document_reactions)
      rows = docs.map { |doc| Row.new(document: doc, result: FreshnessStatus.call(doc)) }

      {
        total_count: rows.size,
        healthy_count: rows.count { |r| r.result.status == "healthy" },
        warning_count: rows.count { |r| r.result.status == "warning" },
        needs_attention_count: rows.count { |r| r.result.status == "needs_attention" },
        groups: grouped_rows(rows)
      }
    end

    private

    def grouped_rows(rows)
      by_kind = rows.group_by { |r| r.document.kind }

      Document::KIND_GROUPS.map do |group|
        kinds = group[:kinds].filter_map do |kind|
          kind_rows = by_kind[kind]
          next if kind_rows.blank?

          {
            kind: kind,
            label: Document.kind_label(kind),
            rows: kind_rows.sort_by { |r| [FreshnessStatus::STATUS_RANK.fetch(r.result.status) * -1, r.document.title.to_s] }
          }
        end

        {
          key: group[:key],
          title: group[:title],
          kinds: kinds
        }
      end.reject { |g| g[:kinds].empty? }
    end
  end
end
