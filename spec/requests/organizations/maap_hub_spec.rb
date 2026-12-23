require 'rails_helper'

RSpec.describe 'Organizations::MaapHub', type: :request do
  let(:person) { create(:person) }
  let(:organization) { create(:organization) }

  describe 'GET /organizations/:organization_id/maap' do
    context 'when signed in as a teammate' do
      before { sign_in_as_teammate_for_request(person, organization) }

      it 'renders Explore MAAP with Milestones, Abilities, Assignments, Positions in order' do
        get organization_maap_hub_path(organization)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Explore MAAP')
        expect(response.body).to include('maapHubPageHelp')

        labels = Nokogiri::HTML(response.body).css('.list-group-item a.fw-semibold').map { |link| link.text.strip }
        expect(labels).to eq(%w[Milestones Abilities Assignments Positions])
      end

      it 'links each object to its lenses' do
        get organization_maap_hub_path(organization)

        expect(response.body).to include(celebrate_milestones_organization_path(organization))
        expect(response.body).to include(organization_positions_path(organization))
        expect(response.body).to include(organization_insights_milestones_path(organization))
      end
    end

    context 'when not signed in' do
      it 'redirects to login' do
        get organization_maap_hub_path(organization)

        expect(response).to have_http_status(:redirect)
      end
    end
  end
end
