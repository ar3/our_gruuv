# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Public marketing pages', type: :request do
  describe 'GET /' do
    it 'returns the outcomes home when logged out' do
      get root_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Continuous clarity. Unfading growth.')
      expect(response.body).to include('without the busy work')
      expect(response.body).to include('Start Free')
      expect(response.body).to include(solutions_path)
      expect(response.body).to include('Three outcomes')
      expect(response.body).to include('How it benefits each seat')
      expect(response.body).not_to include('Taste-test')
      expect(response.body).not_to include('Variant')
    end

    it 'redirects logged-in visitors to the app' do
      person = create(:person)
      organization = create(:organization)
      sign_in_as_teammate_for_request(person, organization)

      get root_path

      expect(response).to have_http_status(:redirect)
    end

    it 'shows the marketing home to logged-in visitors when marketing is present' do
      person = create(:person)
      organization = create(:organization)
      sign_in_as_teammate_for_request(person, organization)

      get root_path(marketing: 1)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Continuous clarity. Unfading growth.')
      expect(response.body).to include('Start Free')
      expect(response.body).to include('marketing-body')
    end
  end

  describe 'GET /solutions' do
    it 'returns solutions by persona' do
      get solutions_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Replace glorified forms with a talent growth system')
      expect(response.body).to include('Challenge')
      expect(response.body).to include('Clarity')
      expect(response.body).to include('Continuous Feedback')
      expect(response.body).to include('MAAP')
      expect(response.body).to include(og3_goals_path)
      expect(response.body).to include('OG3 Goals')
    end
  end

  describe 'GET /flow-state' do
    it 'returns flow state manifesto' do
      get flow_state_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Challenge. Clarity. Continuous Feedback.')
      expect(response.body).to include('research behind peak work')
      expect(response.body).to include('What we believe')
      expect(response.body).to include('Csikszentmihalyi')
    end
  end

  describe 'GET /og3-goals' do
    it 'returns the OG3 Progressive Outcome theory page' do
      get og3_goals_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('OG3 Progressive Outcome')
      expect(response.body).to include('Commit')
      expect(response.body).to include('Stretch')
      expect(response.body).to include('Transform')
      expect(response.body).to include('ALWAYS LEARN')
      expect(response.body).to include('on / off track')
      expect(response.body).to include('Demo confidence check')
      expect(response.body).to include('Notes / Learnings')
      expect(response.body).to include('Rocks')
      expect(response.body).to include('cross off an accomplishment as DONE')
      expect(response.body).not_to include('progressive_outcome')
      expect(response.body).not_to include('Internally we')
    end
  end

  describe 'GET /eos' do
    it 'returns the EOS compare page' do
      get eos_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Keep your L10s. Take seats to every person.')
      expect(response.body).to include('alternative to the EOS Accountability Chart')
      expect(response.body).to include('Outcome Chart')
      expect(response.body).to include('Scorecard')
      expect(response.body).to include('Keep the scorecard you already trust.')
      expect(response.body).to include('Keep running Level 10. That meeting stays in EOS.')
      expect(response.body).to include('Stay with IDS for working through problems.')
      expect(response.body).to include('Keep your Issues List where the leadership team already works it.')
      expect(response.body).not_to include('The EOS version is great')
      expect(response.body).to include(og3_goals_path)
      expect(response.body).to include('Love EOS? Keep your L10s.')
      expect(response.body).to include(in_the_gruuv_path)
      expect(response.body).to include(pricing_path)
      header_row = response.body[/<tr>\s*<th>EOS tool<\/th>.*?<\/tr>/m]
      expect(header_row.index('Great until')).to be < header_row.index('OurGruuv version')
      expect(response.body).to include('colspan="2"')
      expect(response.body).not_to include('Not replaced')
    end
  end

  describe 'GET /in-the-gruuv' do
    it 'returns the WIN engagement story' do
      get in_the_gruuv_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('In the Gruuv. WIN.')
      expect(response.body).to include('Where I stand')
      expect(response.body).to include('Improving daily')
      expect(response.body).to include('Now grooving')
      expect(response.body).to include('Why not eNPS')
      expect(response.body).to include('Love Officevibe? Keep it.')
      expect(response.body).to include('Live company scores')
      expect(response.body).to include('CareerPlug')
      expect(response.body).to include(eos_path)
      expect(response.body).to include(pricing_path)
    end
  end

  describe 'GET /pricing' do
    it 'returns live value-event pricing' do
      get pricing_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Pay for engagement, not empty seats')
      expect(response.body).to include('$1.00')
      expect(response.body).to include('$0.50')
      expect(response.body).to include('$0.25')
      expect(response.body).to include('Ability milestone')
      expect(response.body).to include('Consult OG consultation')
      expect(response.body).to include('Goal confidence check')
      expect(response.body).to include('PEPM from value delivered')
      expect(response.body).to include('No minimums')
      expect(response.body).to include('active teammate')
      expect(response.body).to include(in_the_gruuv_path)
      expect(response.body).not_to include('$3')
      expect(response.body).not_to include('PEPM cap')
    end
  end

  describe 'marketing footer' do
    it 'links Work w/ EOS, In the Gruuv, and Pricing' do
      get pricing_path

      expect(response.body).to include(eos_path)
      expect(response.body).to include('Work w/ EOS')
      expect(response.body).to include(in_the_gruuv_path)
      expect(response.body).to include('In the Gruuv')
    end
  end

  describe 'GET /start-free' do
    it 'returns the wizard outline stub' do
      get start_free_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Wizard outline')
      expect(response.body).to include('Not implemented yet')
      expect(response.body).to include('job description')
    end
  end
end
