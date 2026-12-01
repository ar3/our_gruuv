# frozen_string_literal: true

class WeeklyRebuildPgSearchIndexesJob < ApplicationJob
  queue_as :default

  def perform
    PgSearchHealthService.rebuild_all
  end
end
