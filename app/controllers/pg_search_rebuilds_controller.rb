# frozen_string_literal: true

# OG-admin only: enqueue a full PgSearch multisearch rebuild.
class PgSearchRebuildsController < ApplicationController
  before_action :authenticate_person!
  after_action :verify_authorized

  def create
    authorize :pg_search_rebuild, :create?

    WeeklyRebuildPgSearchIndexesJob.perform_later
    redirect_to organizations_path, notice: "Search index rebuild queued. It will run in the background."
  end
end
