# spec/support/query_count_helpers.rb
#
# Query-budget checks for pages and services that render lists. Bullet only sees
# association N+1s; these also catch per-row `where`/`pick`/`exists?` lookups.
module QueryCountHelpers
  # Database queries run inside the block, ignoring schema lookups and query-cache hits.
  def count_queries(&block)
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end

  # Runs `action` once to warm caches, counts its queries, runs `grow` (add more rows of
  # whatever the page lists), and expects the same count again — no per-row queries.
  def expect_flat_query_count(grow:, &action)
    action.call
    baseline = count_queries(&action)
    grow.call
    grown = count_queries(&action)

    expect(grown).to eq(baseline),
      "expected query count to stay at #{baseline} as rows grew, got #{grown} (per-row queries?)"
  end
end

RSpec.configure do |config|
  config.include QueryCountHelpers
end
