# frozen_string_literal: true

module Insights
  # Stacked column data for page visits per quarter: each quarter's top pages (by visits,
  # grouped by route pattern) are their own segments, and everything else is "Other pages",
  # so each column totals that quarter's visits. Points carry the distinct teammate count.
  class PageVisitsByQuarterChart
    TOP_PAGES_PER_QUARTER = 5
    QUARTER_COUNT = 8
    OTHER_LABEL = "Other pages"

    def self.call(...) = new(...).call

    def initialize(person_ids:, as_of: Time.current, quarter_count: QUARTER_COUNT)
      @person_ids = person_ids
      @quarters = quarter_starts(as_of, quarter_count)
    end

    def call
      by_quarter = tally_by_quarter
      first_index = @quarters.index { |quarter| by_quarter[quarter].present? }
      return { categories: [], series: [] } unless first_index

      quarters = @quarters.drop(first_index)
      top_by_quarter = quarters.to_h { |quarter| [quarter, top_patterns(by_quarter[quarter])] }

      {
        categories: quarters.map { |quarter| PageVisit.quarter_label(quarter) },
        series: page_series(quarters, by_quarter, top_by_quarter) + [other_series(quarters, by_quarter, top_by_quarter)]
      }
    end

    private

    def quarter_starts(as_of, count)
      current = PageVisit.quarter_start_for(as_of)
      (count - 1).downto(0).map { |offset| current << (offset * 3) }
    end

    # { quarter => { pattern => { visits: Integer, people: Set } } }
    def tally_by_quarter
      tallies = Hash.new { |h, quarter| h[quarter] = Hash.new { |inner, pattern| inner[pattern] = { visits: 0, people: Set.new } } }

      PageVisit
        .where(person_id: @person_ids, quarter_start: @quarters.first..@quarters.last)
        .pluck(:quarter_start, :url, :visit_count, :person_id)
        .each do |quarter, url, visit_count, person_id|
          tally = tallies[quarter][Insights::PageVisitPathNormalizer.call(url)]
          tally[:visits] += visit_count.to_i
          tally[:people] << person_id
        end

      tallies
    end

    def top_patterns(patterns)
      patterns.sort_by { |pattern, tally| [-tally[:visits], pattern] }.first(TOP_PAGES_PER_QUARTER).map(&:first)
    end

    # One series per pattern that is top-ranked in at least one quarter, biggest overall first.
    def page_series(quarters, by_quarter, top_by_quarter)
      totals = Hash.new(0)
      top_by_quarter.each do |quarter, patterns|
        patterns.each { |pattern| totals[pattern] += by_quarter[quarter][pattern][:visits] }
      end

      patterns = totals.sort_by { |pattern, visits| [-visits, pattern] }.map(&:first)
      names = series_names(patterns)

      patterns.map do |pattern|
        {
          name: names[pattern],
          data: quarters.map do |quarter|
            next nil unless top_by_quarter[quarter].include?(pattern)

            tally = by_quarter[quarter][pattern]
            { y: tally[:visits], teammates: tally[:people].size }
          end
        }
      end
    end

    # Index and detail pages share a label ("Assignments"), so colliding labels get a suffix,
    # and the raw pattern if they still collide.
    def series_names(patterns)
      labels = patterns.to_h { |pattern| [pattern, Insights::PageVisitPathNormalizer.label_for(pattern)] }
      colliding = labels.values.tally.select { |_label, count| count > 1 }.keys

      named = labels.to_h do |pattern, label|
        next [pattern, label] unless colliding.include?(label)

        [pattern, "#{label} (#{pattern.end_with?('/:id') ? 'detail' : 'list'})"]
      end
      still_colliding = named.values.tally.select { |_name, count| count > 1 }.keys
      named.to_h { |pattern, name| [pattern, still_colliding.include?(name) ? pattern : name] }
    end

    def other_series(quarters, by_quarter, top_by_quarter)
      {
        name: OTHER_LABEL,
        color: "#adb5bd",
        data: quarters.map do |quarter|
          rest = by_quarter[quarter].except(*top_by_quarter[quarter]).values
          next nil if rest.empty?

          { y: rest.sum { |tally| tally[:visits] }, teammates: rest.map { |tally| tally[:people] }.reduce(:|).size }
        end
      }
    end
  end
end
