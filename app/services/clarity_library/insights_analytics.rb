# frozen_string_literal: true

module ClarityLibrary
  class InsightsAnalytics
    def initialize(organization:, chart_range:, documents: nil)
      @organization = organization
      @chart_range = chart_range
      @documents = documents
    end

    def call
      docs = (@documents || Document.unarchived.for_organization(@organization))
               .for_organization(@organization)
               .includes(:document_reactions)
               .to_a
      {
        kind_distribution: kind_distribution(docs),
        status_over_time: status_over_time(docs),
        album_distribution: album_distribution(docs)
      }
    end

    private

    def kind_distribution(docs)
      category_counts = Hash.new { |h, k| h[k] = Hash.new(0) }

      docs.each do |doc|
        result = FreshnessStatus.call(doc)
        category_counts[result.category_key][result.status] += 1
      end

      Document::KIND_GROUPS.map do |group|
        counts = category_counts[group[:key]]
        {
          category_key: group[:key],
          title: group[:title],
          healthy: counts["healthy"],
          warning: counts["warning"],
          needs_attention: counts["needs_attention"],
          total: counts.values.sum
        }
      end
    end

    def album_distribution(docs)
      visible_ids = docs.map(&:id)
      ClarityAlbum.active.for_organization(@organization).ordered.map do |album|
        count = Document.unarchived
                        .where(id: visible_ids)
                        .joins(:clarity_album_documents)
                        .where(clarity_album_documents: { clarity_album_id: album.self_and_descendant_ids })
                        .distinct
                        .count
        { name: album.display_name, count: count }
      end
    end

    def status_over_time(docs)
      weeks = week_ends_in_range
      weeks.map do |week_end|
        counts = Hash.new(0)
        docs.each do |doc|
          next if doc.created_at > week_end

          status = FreshnessStatus.call(doc, as_of: week_end).status
          counts[status] += 1
        end
        {
          week_end: week_end.to_date,
          healthy: counts["healthy"],
          warning: counts["warning"],
          needs_attention: counts["needs_attention"]
        }
      end
    end

    def week_ends_in_range
      start_time = @chart_range.begin
      end_time = @chart_range.end
      cursor = start_time.to_date.end_of_week
      ends = []
      while cursor <= end_time.to_date
        ends << cursor.end_of_day
        cursor += 7.days
      end
      ends << end_time if ends.empty? || ends.last.to_date < end_time.to_date
      ends
    end
  end
end
