# frozen_string_literal: true

require "rails_helper"

RSpec.describe Insights::PageVisitsByQuarterChart do
  let(:people) { create_list(:person, 3) }
  let(:as_of) { Time.zone.local(2026, 11, 15, 12) }

  def visit(person, url, count, at)
    create(:page_visit, person: person, url: url, visit_count: count, visited_at: at)
  end

  it "stacks each quarter's top 5 pages and rolls the rest into Other pages" do
    q3 = Time.zone.local(2026, 8, 1)
    q4 = Time.zone.local(2026, 11, 1)

    # Q3: six pages, so the smallest one lands in Other pages
    { "/a" => 60, "/b" => 50, "/c" => 40, "/d" => 30, "/e" => 20, "/f" => 10 }.each do |url, count|
      visit(people[0], url, count, q3)
    end
    visit(people[1], "/a", 5, q3)

    # Q4: one page only
    visit(people[2], "/g", 7, q4)

    chart = described_class.call(person_ids: people.map(&:id), as_of: as_of)

    expect(chart[:categories]).to eq(["Q3 2026", "Q4 2026"])

    by_name = chart[:series].index_by { |series| series[:name] }
    expect(by_name.keys.last).to eq(described_class::OTHER_LABEL)

    a_series = chart[:series].find { |series| series[:data].first&.dig(:y) == 65 }
    expect(a_series[:data]).to eq([{ y: 65, teammates: 2 }, nil])

    other = by_name[described_class::OTHER_LABEL]
    expect(other[:data]).to eq([{ y: 10, teammates: 1 }, nil])

    q3_total = chart[:series].sum { |series| series[:data].first&.dig(:y).to_i }
    expect(q3_total).to eq(215)

    q4_segments = chart[:series].filter_map { |series| series[:data].last }
    expect(q4_segments).to eq([{ y: 7, teammates: 1 }])
  end

  it "only counts the given people and drops leading empty quarters" do
    visit(people[0], "/a", 3, Time.zone.local(2026, 11, 1))
    visit(create(:person), "/a", 99, Time.zone.local(2026, 11, 1))

    chart = described_class.call(person_ids: [people[0].id], as_of: as_of)

    expect(chart[:categories]).to eq(["Q4 2026"])
    expect(chart[:series].sum { |series| series[:data].first&.dig(:y).to_i }).to eq(3)
  end

  it "returns empty data when there are no visits" do
    expect(described_class.call(person_ids: [people[0].id], as_of: as_of)).to eq(categories: [], series: [])
  end

  it "adds list/detail suffixes when an index and a detail page share a label" do
    visit(people[0], "/organizations/1/assignments", 5, Time.zone.local(2026, 11, 1))
    visit(people[0], "/organizations/1/assignments/42", 4, Time.zone.local(2026, 11, 1))

    names = described_class.call(person_ids: [people[0].id], as_of: as_of)[:series].map { |series| series[:name] }

    expect(names).to include("Assignments (list)", "Assignments (detail)")
  end
end
