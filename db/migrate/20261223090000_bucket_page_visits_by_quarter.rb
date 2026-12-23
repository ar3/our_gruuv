# frozen_string_literal: true

# Page visits become one row per person, URL, and quarter. Existing lifetime rows
# are placed in the quarter of their last visit.
class BucketPageVisitsByQuarter < ActiveRecord::Migration[8.0]
  def up
    add_column :page_visits, :quarter_start, :date

    execute <<~SQL
      UPDATE page_visits
      SET quarter_start = date_trunc('quarter', COALESCE(visited_at, created_at))::date
    SQL

    change_column_null :page_visits, :quarter_start, false
    remove_index :page_visits, name: "index_page_visits_on_person_id_and_url_unique"
    add_index :page_visits, [:person_id, :url, :quarter_start],
              unique: true, name: "index_page_visits_on_person_url_quarter"
    add_index :page_visits, :quarter_start
  end

  def down
    execute <<~SQL
      UPDATE page_visits pv
      SET visit_count = agg.total, visited_at = agg.last_visit
      FROM (
        SELECT person_id, url, SUM(visit_count) AS total, MAX(visited_at) AS last_visit
        FROM page_visits GROUP BY person_id, url
      ) agg
      WHERE pv.person_id = agg.person_id AND pv.url = agg.url
    SQL
    execute <<~SQL
      DELETE FROM page_visits pv
      USING (
        SELECT person_id, url, MAX(id) AS keep_id FROM page_visits GROUP BY person_id, url
      ) agg
      WHERE pv.person_id = agg.person_id AND pv.url = agg.url AND pv.id <> agg.keep_id
    SQL

    remove_index :page_visits, :quarter_start
    remove_index :page_visits, name: "index_page_visits_on_person_url_quarter"
    add_index :page_visits, [:person_id, :url], unique: true, name: "index_page_visits_on_person_id_and_url_unique"
    remove_column :page_visits, :quarter_start
  end
end
