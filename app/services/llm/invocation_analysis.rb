# frozen_string_literal: true

module Llm
  # Aggregates invocation cost, speed, usage, and review outcomes for the admin page.
  class InvocationAnalysis
    Row = Data.define(
      :purpose,
      :model_id,
      :effort,
      :count,
      :failure_rate,
      :total_cost_micros,
      :average_cost_micros,
      :median_duration_ms,
      :p90_duration_ms,
      :average_input_tokens,
      :average_output_tokens,
      :average_thinking_tokens,
      :promoted_rate,
      :dismissed_rate,
      :confirmed_rate,
      :followed_up_rate
    )

    def self.call
      new.call
    end

    def call
      LlmInvocation.all.group_by { |row| [row.purpose, row.model_id, row.effort] }.map do |(purpose, model_id, effort), rows|
        durations = rows.map(&:duration_ms).compact.sort
        count = rows.size
        failed = rows.count { |row| row.status == "failed" }
        costs = rows.map(&:cost_micros).compact
        Row.new(
          purpose: purpose,
          model_id: model_id,
          effort: effort,
          count: count,
          failure_rate: rate(failed, count),
          total_cost_micros: costs.sum,
          average_cost_micros: costs.empty? ? nil : (costs.sum.to_f / costs.size).round,
          median_duration_ms: percentile(durations, 0.5),
          p90_duration_ms: percentile(durations, 0.9),
          average_input_tokens: average(rows.map(&:input_tokens)),
          average_output_tokens: average(rows.map(&:output_tokens)),
          average_thinking_tokens: average(rows.map(&:thinking_tokens)),
          promoted_rate: rate(rows.count { |row| row.accuracy_promoted_count.to_i.positive? || row.outcome == "promoted" }, count),
          dismissed_rate: rate(rows.count { |row| row.accuracy_dismissed_count.to_i.positive? || row.outcome == "dismissed" }, count),
          confirmed_rate: rate(rows.count { |row| row.outcome == "confirmed" || row.usage_outcome == "confirmed" }, count),
          followed_up_rate: rate(rows.count { |row| row.usage_outcome == "followed_up" }, count)
        )
      end.sort_by { |row| [row.purpose.to_s, row.model_id.to_s, row.effort.to_s] }
    end

    private

    def rate(part, total)
      return 0.0 if total.to_i.zero?

      ((part.to_f / total) * 100).round(1)
    end

    def average(values)
      present = values.compact
      return nil if present.empty?

      (present.sum.to_f / present.size).round(1)
    end

    def percentile(sorted, fraction)
      return nil if sorted.empty?

      index = ((sorted.length - 1) * fraction).round
      sorted[index]
    end
  end
end
