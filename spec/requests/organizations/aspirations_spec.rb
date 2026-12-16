require 'rails_helper'

RSpec.describe 'Organizations::Aspirations', type: :request do
  let(:organization) { create(:organization) }
  let(:other_organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:admin) { create(:person, :admin) }
  let(:maap_user) { create(:person) }
  let(:aspiration) { create(:aspiration, company: organization) }

  let(:person_teammate) { create(:teammate, person: person, organization: organization, can_manage_maap: false) }
  let(:maap_user_teammate) { create(:teammate, person: maap_user, organization: organization, can_manage_maap: true) }
  let(:admin_teammate) { create(:teammate, person: admin, organization: organization) }

  before do
    # Temporarily disable PaperTrail for request tests to avoid controller_info issues
    PaperTrail.enabled = false
  end

  after do
    # Re-enable PaperTrail after tests
    PaperTrail.enabled = true
  end

  describe 'GET /organizations/:organization_id/aspirations' do
    context 'when user is a regular teammate' do
      before do
        person_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'allows access to index' do
        get organization_aspirations_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Aspirations')
      end

      it 'shows Values object lens header with page help' do
        get organization_aspirations_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Switch object')
        expect(response.body).to include('Switch page type')
        expect(response.body).to include('valuesListPageHelp')
        expect(response.body).to include('Goal of this page')
        expect(response.body).to include(organization_values_health_path(organization))
        expect(response.body).to include(organization_insights_values_path(organization))
      end
    end

    context 'when user has MAAP permissions' do
      before do
        maap_user_teammate # Ensure teammate is created with can_manage_maap: true
        sign_in_as_teammate_for_request(maap_user, organization)
      end

      it 'allows access to index' do
        get organization_aspirations_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Aspirations')
      end

      it 'shows Add new Value control for MAAP managers' do
        get organization_aspirations_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('aria-label="Add new Value"')
        expect(response.body).to include(new_organization_aspiration_path(organization))
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access to index' do
        get organization_aspirations_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Aspirations')
      end
    end
  end

  describe 'GET /organizations/:organization_id/aspirations/:id' do
    context 'when user is a regular teammate' do
      before do
        person_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'allows access to show' do
        get organization_aspiration_path(organization, aspiration)
        expect(response).to have_http_status(:success)
        expect(response.body).to include(aspiration.name)
        expect(response.body).to include("View full change history")
        expect(response.body).to include("Who has viewed this")
        expect(response.body).to include("/view_history")
        expect(response.body).to include("item_type=Aspiration")
        expect(response.body).to include("item_id=#{aspiration.id}")
      end

      it 'places linked Clarity docs above Public Kudos' do
        document = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Value Notes")
        document.document_links.create!(linkable: aspiration)

        get organization_aspiration_path(organization, aspiration)

        expect(response).to have_http_status(:success)
        expect(response.body).to include("Clarity docs linked to #{aspiration.name}")
        expect(response.body).to include("Value Notes")
        expect(response.body).to include(choose_clarity_document_organization_aspiration_path(organization, aspiration))
        expect(response.body.index("Clarity docs linked to #{aspiration.name}")).to be < response.body.index("Public Kudos")
      end

      it 'shows teammate lens CTA to the 1-by-1 aspiration page and omits Associated Goals on catalog show' do
        get organization_aspiration_path(organization, aspiration)
        lens_href = organization_teammate_aspiration_path(organization, person_teammate, aspiration)
        expect(response.body).to include(lens_href)
        expect(response.body).to include('btn-outline-secondary btn-sm w-100')
        expect(response.body).not_to include('Associated Goals')
      end
    end

    context 'when user has MAAP permissions' do
      before do
        maap_user_teammate # Ensure teammate is created with can_manage_maap: true
        sign_in_as_teammate_for_request(maap_user, organization)
      end

      it 'allows access to show' do
        get organization_aspiration_path(organization, aspiration)
        expect(response).to have_http_status(:success)
        expect(response.body).to include(aspiration.name)
      end

      it 'shows values expectation alignment score as not calculated yet' do
        get organization_aspiration_path(organization, aspiration)
        expect(response.body).to include("Values Expectation Alignment Score")
        expect(response.body).to include("Not calculated yet")
      end

      it 'queues values expectation alignment score refresh' do
        expect {
          post refresh_expectation_alignment_score_organization_aspiration_path(organization, aspiration)
        }.to have_enqueued_job(AspirationExpectationAlignmentScoreRefreshJob).with(aspiration.id)

        expect(response).to redirect_to(organization_aspiration_path(organization, aspiration))
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access to show' do
        get organization_aspiration_path(organization, aspiration)
        expect(response).to have_http_status(:success)
        expect(response.body).to include(aspiration.name)
      end
    end
  end

  describe 'GET /organizations/:organization_id/aspirations/:id - observations section' do
    let(:observer) { create(:person) }
    let(:observer_teammate) { create(:teammate, person: observer, organization: organization) }
    let(:observed_person) { create(:person) }
    let(:observed_teammate) { create(:teammate, person: observed_person, organization: organization) }
    
    let(:public_to_company_observation) do
      obs = create(:observation,
        observer: observer,
        company: organization,
        privacy_level: :public_to_company,
        observation_type: :kudos,
        story: 'Public to company observation')
      obs.update!(published_at: 1.day.ago)
      obs
    end

    let(:public_to_world_observation) do
      obs = create(:observation,
        observer: observer,
        company: organization,
        privacy_level: :public_to_world,
        observation_type: :kudos,
        story: 'Public to world observation')
      obs.update!(published_at: 2.days.ago)
      obs
    end

    let(:private_observation) do
      obs = create(:observation,
        observer: observer,
        company: organization,
        privacy_level: :observed_only,
        observation_type: :kudos,
        story: 'Private observation')
      obs.update!(published_at: 3.days.ago)
      obs
    end

    let(:draft_observation) do
      create(:observation,
        observer: observer,
        company: organization,
        privacy_level: :public_to_company,
        observation_type: :kudos,
        story: 'Draft observation')
      # published_at remains nil (draft) - don't call update!
    end

    before do
      observer_teammate
      observed_teammate
      sign_in_as_teammate_for_request(person, organization)
    end

    context 'when there are public kudos for the aspiration' do
      before do
        # Create observation ratings linking observations to the aspiration
        create(:observation_rating, 
          observation: public_to_company_observation,
          rateable: aspiration,
          rating: :strongly_agree)
        create(:observation_rating,
          observation: public_to_world_observation,
          rateable: aspiration,
          rating: :agree)
        # Create private and draft observations that should NOT appear
        create(:observation_rating,
          observation: private_observation,
          rateable: aspiration,
          rating: :agree)
        create(:observation_rating,
          observation: draft_observation,
          rateable: aspiration,
          rating: :agree)
      end

      it 'displays public kudos in wall view' do
        get organization_aspiration_path(organization, aspiration)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Public Kudos')
        expect(response.body).to include('Public to company observation')
        expect(response.body).to include('Public to world observation')
        expect(response.body).not_to include('Private observation')
        expect(response.body).not_to include('Draft observation')
      end
    end

    context 'when there are no public kudos for the aspiration' do
      it 'displays a message indicating no public kudos' do
        get organization_aspiration_path(organization, aspiration)
        expect(response).to have_http_status(:success)
        expect(response.body).to include("No public kudos for #{aspiration.name} yet.")
      end
    end
  end

  describe 'GET /organizations/:organization_id/aspirations/new' do
    context 'when user is a regular teammate' do
      before do
        person_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'denies access' do
        get new_organization_aspiration_path(organization)
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
      end
    end

    context 'when user has MAAP permissions' do
      before do
        maap_user_teammate # Ensure teammate is created with can_manage_maap: true
        sign_in_as_teammate_for_request(maap_user, organization)
      end

      it 'allows access' do
        get new_organization_aspiration_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('New Aspiration')
      end
    end

    context 'when user is admin' do
      before do
        # Ensure admin person has og_admin set
        admin.update!(og_admin: true) unless admin.og_admin?
        admin_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access' do
        get new_organization_aspiration_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('New Aspiration')
      end
    end
  end

  describe 'POST /organizations/:organization_id/aspirations' do
    let(:valid_params) do
      {
        aspiration: {
          name: 'Test Aspiration',
          description: 'Test Description',
          sort_order: 1,
          organization_id: organization.id,
          version_type: 'ready'
        }
      }
    end

    let(:valid_params_without_version) do
      {
        aspiration: {
          name: 'Test Aspiration',
          description: 'Test description',
          sort_order: 10
        }
      }
    end

    context 'when user is a regular teammate' do
      before do
        person_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'denies access' do
        post organization_aspirations_path(organization), params: valid_params
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
      end
    end

    context 'when user has MAAP permissions' do
      before do
        maap_user_teammate # Ensure teammate is created with can_manage_maap: true
        sign_in_as_teammate_for_request(maap_user, organization)
      end

      it 'allows access and creates aspiration' do
        expect {
          post organization_aspirations_path(organization), params: valid_params
        }.to change(Aspiration, :count).by(1)
        
        expect(response).to have_http_status(:redirect)
        expect(Aspiration.last.name).to eq('Test Aspiration')
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access and creates aspiration' do
        expect {
          post organization_aspirations_path(organization), params: valid_params
        }.to change(Aspiration, :count).by(1)
        
        expect(response).to have_http_status(:redirect)
        expect(Aspiration.last.name).to eq('Test Aspiration')
      end
    end
  end

  describe 'GET /organizations/:organization_id/aspirations/:id/edit' do
    context 'when user is a regular teammate' do
      before do
        person_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'denies access' do
        get edit_organization_aspiration_path(organization, aspiration)
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
      end
    end

    context 'when user has MAAP permissions' do
      before do
        maap_user_teammate # Ensure teammate is created with can_manage_maap: true
        sign_in_as_teammate_for_request(maap_user, organization)
      end

      it 'allows access' do
        get edit_organization_aspiration_path(organization, aspiration)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Edit Aspiration')
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access' do
        get edit_organization_aspiration_path(organization, aspiration)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Edit Aspiration')
      end
    end
  end

  describe 'PATCH /organizations/:organization_id/aspirations/:id' do
    let(:update_params) do
      {
        aspiration: {
          name: 'Updated Aspiration',
          description: 'Updated description',
          version_type: 'clarifying'
        }
      }
    end

    context 'when user is a regular teammate' do
      before do
        person_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'denies access' do
        patch organization_aspiration_path(organization, aspiration), params: update_params
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
        expect(aspiration.reload.name).not_to eq('Updated Aspiration')
      end
    end

    context 'when user has MAAP permissions' do
      before do
        maap_user_teammate # Ensure teammate is created with can_manage_maap: true
        sign_in_as_teammate_for_request(maap_user, organization)
      end

      it 'allows access and updates aspiration' do
        patch organization_aspiration_path(organization, aspiration), params: update_params
        expect(response).to have_http_status(:redirect)
        expect(aspiration.reload.name).to eq('Updated Aspiration')
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access and updates aspiration' do
        patch organization_aspiration_path(organization, aspiration), params: update_params
        expect(response).to have_http_status(:redirect)
        expect(aspiration.reload.name).to eq('Updated Aspiration')
      end
    end
  end

  describe 'DELETE /organizations/:organization_id/aspirations/:id' do
    context 'when user is a regular teammate' do
      before do
        person_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'denies access' do
        delete organization_aspiration_path(organization, aspiration)
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
        expect(aspiration.reload.deleted_at).to be_nil
      end
    end

    context 'when user has MAAP permissions' do
      before do
        maap_user_teammate # Ensure teammate is created with can_manage_maap: true
        sign_in_as_teammate_for_request(maap_user, organization)
      end

      it 'allows access and soft deletes aspiration' do
        delete organization_aspiration_path(organization, aspiration)
        expect(response).to have_http_status(:redirect)
        expect(aspiration.reload.deleted_at).not_to be_nil
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate # Ensure teammate is created
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access and soft deletes aspiration' do
        delete organization_aspiration_path(organization, aspiration)
        expect(response).to have_http_status(:redirect)
        expect(aspiration.reload.deleted_at).not_to be_nil
      end
    end
  end
end
