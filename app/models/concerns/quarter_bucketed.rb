# frozen_string_literal: true

# Rows tallied per calendar quarter in a `quarter_start` date column.
module QuarterBucketed
  extend ActiveSupport::Concern

  included do
    # Includes every quarter that overlaps the range, so totals can include days outside it.
    scope :overlapping, lambda { |range|
      next all unless range

      where(quarter_start: quarter_start_for(range.begin)..range.end.to_date)
    }
  end

  class_methods do
    def quarter_start_for(time)
      time.to_date.beginning_of_quarter
    end

    def quarter_label(date)
      "Q#{(date.month - 1) / 3 + 1} #{date.year}"
    end

    # "Q4 2026", "Q3–Q4 2026", or "Q4 2025–Q1 2026"
    def quarters_label_for(range)
      first = quarter_start_for(range.begin)
      last = quarter_start_for(range.end)
      return quarter_label(first) if first == last
      return "Q#{(first.month - 1) / 3 + 1}–#{quarter_label(last)}" if first.year == last.year

      "#{quarter_label(first)}–#{quarter_label(last)}"
    end
  end
end
