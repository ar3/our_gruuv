require 'rails_helper'

RSpec.describe 'Organizations::AdminDirectory', type: :request do
  let(:person) { create(:person) }
  let(:organization) { create(:organization) }

  describe 'GET /organizations/:organization_id/admin' do
    context 'when signed in as a teammate' do
      before { sign_in_as_teammate_for_request(person, organization) }

      it 'renders the Admin Directory with series switcher and page help' do
        get organization_admin_directory_path(organization)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Switch Admin page')
        expect(response.body).to include('adminDirectoryPageHelp')
        expect(response.body).to include('Directory')
        expect(response.body).to include(organization_integrations_path(organization))
        expect(response.body).to include(organization_value_path(organization))
        expect(response.body).not_to include(organization_aspirations_path(organization))
      end

      it 'lists permission-gated admin pages when allowed' do
        allow_any_instance_of(OrganizationPolicy).to receive(:view_company_preferences?).and_return(true)
        allow_any_instance_of(OrganizationPolicy).to receive(:view_bulk_sync_events?).and_return(true)

        get organization_admin_directory_path(organization)

        expect(response.body).to include(edit_organization_company_preference_path(organization))
        expect(response.body).to include(organization_bulk_sync_events_path(organization))
        expect(response.body).to include(organization_bulk_downloads_path(organization))
      end
    end

    context 'when not signed in' do
      it 'redirects to login' do
        get organization_admin_directory_path(organization)

        expect(response).to have_http_status(:redirect)
      end
    end
  end

  describe 'Admin series header on admin pages' do
    before { sign_in_as_teammate_for_request(person, organization) }

    it 'shows the Admin switcher and Admin crumb on Integrations' do
      get organization_integrations_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Switch Admin page')
      expect(response.body).to include(organization_admin_directory_path(organization))
    end

    it 'shows the Admin switcher and page help on Value' do
      get organization_value_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Switch Admin page')
      expect(response.body).to include('valuePageHelp')
    end
  end
end
