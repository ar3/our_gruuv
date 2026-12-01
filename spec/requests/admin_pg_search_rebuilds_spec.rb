# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin PgSearch Rebuilds', type: :request do
  let(:organization) { create(:organization) }

  describe 'POST /admin/pg_search_rebuild' do
    context 'as og_admin' do
      let(:person) { create(:person, :admin) }

      before { sign_in_as_teammate_for_request(person, organization) }

      it 'enqueues a rebuild job and redirects with notice' do
        expect {
          post admin_pg_search_rebuild_path
        }.to have_enqueued_job(WeeklyRebuildPgSearchIndexesJob)

        expect(response).to redirect_to(organizations_path)
        follow_redirect!
        expect(response.body).to include('Search index rebuild queued')
      end
    end

    context 'as non-admin' do
      let(:person) { create(:person) }

      before { sign_in_as_teammate_for_request(person, organization) }

      it 'is forbidden' do
        expect {
          post admin_pg_search_rebuild_path
        }.not_to have_enqueued_job(WeeklyRebuildPgSearchIndexesJob)

        expect(response).to have_http_status(:redirect).or have_http_status(:forbidden)
      end
    end
  end

  describe 'GET /organizations link' do
    let(:person) { create(:person, :admin) }

    before { sign_in_as_teammate_for_request(person, organization) }

    it 'shows the search index rebuild admin section on organizations index' do
      get organizations_path

      expect(response.body).to include('Admin: Search Index')
      expect(response.body).to include('Rebuild search index')
      expect(response.body).to include(admin_pg_search_rebuild_path)
    end
  end
end
