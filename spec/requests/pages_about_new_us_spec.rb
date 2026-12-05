# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Public About and New Us pages', type: :request do
  describe 'GET /about' do
    it 'returns success when logged out' do
      get about_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('About OurGruuv')
      expect(response.body).to include('MAAP')
      expect(response.body).to include(new_us_path)
      expect(response.body).to include('Jobs we')
    end
  end

  describe 'GET /new-us' do
    it 'returns success when logged out' do
      get new_us_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('New Us')
      expect(response.body).to include('The people')
      expect(response.body).to include('AR3')
      expect(response.body).to include('Chaotic Good')
      expect(response.body).to include('Artificer')
      expect(response.body).to include('Skills')
      expect(response.body).to include('Why New Us')
      expect(response.body).to include('ache for')
      expect(response.body).to include('People Partner')
      expect(response.body).to include('Coming soon')
      expect(response.body).to include('Indianapolis')
      expect(response.body).to include('ourgruuv@ar3.me')
      expect(response.body).to include(about_path)
      expect(response.body).to include(root_path(marketing: 1))
    end

    it 'points the logged-in header brand at the marketing home' do
      person = create(:person)
      organization = create(:organization)
      sign_in_as_teammate_for_request(person, organization)

      get new_us_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include(%(class="navbar-brand" href="#{root_path(marketing: 1)}"))
    end
  end

  describe 'GET /ar3' do
    it 'redirects to New Us' do
      get '/ar3'

      expect(response).to redirect_to('/new-us')
    end
  end
end
