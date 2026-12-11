# frozen_string_literal: true

class IndexGoalsSeatsAndClarityAlbumsForSearch < ActiveRecord::Migration[8.0]
  def up
    Goal.find_each(&:update_pg_search_document)
    Seat.find_each(&:update_pg_search_document)
    ClarityAlbum.find_each(&:update_pg_search_document)
  end

  def down
    PgSearch::Document.where(searchable_type: %w[Goal Seat ClarityAlbum]).delete_all
  end
end
