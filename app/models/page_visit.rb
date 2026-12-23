class PageVisit < ApplicationRecord
  include QuarterBucketed

  belongs_to :person

  validates :person, presence: true
  validates :url, presence: true
  validates :quarter_start, presence: true
  validates :visit_count, presence: true, numericality: { greater_than_or_equal_to: 1 }

  before_validation { self.quarter_start ||= self.class.quarter_start_for(visited_at || Time.current) }

  scope :recent, -> { order(visited_at: :desc) }
  scope :for_person, ->(person) { where(person: person) }
  scope :most_visited, -> { order(visit_count: :desc, visited_at: :desc) }
  scope :ordered_by_visited_at, -> { order(visited_at: :desc) }

  # One read-only row per person and URL across all quarters: summed visit_count,
  # latest visited_at, and the page title from the latest visit. Chain other scopes after it.
  def self.lifetime
    rows = unscoped
      .select(
        "MAX(page_visits.id) AS id",
        "page_visits.person_id",
        "page_visits.url",
        "SUM(page_visits.visit_count) AS visit_count",
        "MAX(page_visits.visited_at) AS visited_at",
        "(ARRAY_AGG(page_visits.page_title ORDER BY page_visits.visited_at DESC NULLS LAST))[1] AS page_title",
        "(ARRAY_AGG(page_visits.user_agent ORDER BY page_visits.visited_at DESC NULLS LAST))[1] AS user_agent",
        "MIN(page_visits.created_at) AS created_at",
        "MAX(page_visits.updated_at) AS updated_at",
        "MAX(page_visits.quarter_start) AS quarter_start"
      )
      .group("page_visits.person_id", "page_visits.url")

    from(rows, :page_visits).readonly
  end
end
