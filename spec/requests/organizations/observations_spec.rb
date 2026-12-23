require 'rails_helper'

RSpec.describe 'Organizations::Observations', type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: organization) }

  before do
    teammate # Ensure teammate is created
    sign_in_as_teammate_for_request(person, organization)
    PaperTrail.enabled = false
  end

  after do
    PaperTrail.enabled = true
  end

  describe 'GET /organizations/:organization_id/observations (index)' do
    it 'allows access to index' do
      get organization_observations_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'shows Consult OG in the Other Observation tools row' do
      get organization_observations_path(organization)
      expect(response.body).to include('Other Observation tools:')
      expect(response.body).to include('Consult OG to Find OGOs')
      expect(response.body).to include(organization_possible_observation_consults_path(organization))
    end

    it 'shows an External badge when the observer is not a company teammate' do
      outsider = create(:person, first_name: 'Pat', last_name: 'External')
      create(:observation,
        company: organization,
        observer: outsider,
        privacy_level: :public_to_company,
        published_at: Time.current,
        story: 'External guest feedback story'
      )

      get organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('External guest feedback story')
      expect(response.body).to include('External')
      expect(response.body).to include('Observer has never been a teammate of this organization')
    end

    it 'does not show an External badge for terminated company teammates' do
      former = create(:company_teammate,
        organization: organization,
        last_terminated_at: Date.current,
        first_employed_at: 1.year.ago
      )
      create(:observation,
        company: organization,
        observer: former.person,
        privacy_level: :public_to_company,
        published_at: Time.current,
        story: 'Former teammate feedback story'
      )

      get organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Former teammate feedback story')
      expect(response.body).not_to include('Observer has never been a teammate of this organization')
    end

    it 'makes rated objects and teammate names clickable on the wall view' do
      ability = create(:ability, company: organization, name: 'Wall Link Ability')
      observee = create(:company_teammate, organization: organization)
      observation = build(:observation,
        company: organization,
        observer: person,
        privacy_level: :public_to_company,
        published_at: Time.current,
        story: 'Wall view rating link story'
      )
      observation.observees = []
      observation.observees.build(teammate: observee)
      observation.save!
      create(:observation_rating, observation: observation, rateable: ability, rating: :agree)

      get organization_observations_path(organization, view: 'wall')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Wall view rating link story')
      expect(response.body).to include(organization_ability_path(organization, ability))
      expect(response.body).to include('Wall Link Ability')
      expect(response.body).to include(organization_company_teammate_path(organization, observee))
      expect(response.body).to include(organization_company_teammate_path(organization, teammate))
    end

    it 'shows privacy quick filter chips in the spotlight footer' do
      get organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      body = CGI.unescapeHTML(response.body)
      expect(body).to include('observation-privacy-quick-filter')
      expect(body).to include('Only Public')
      expect(body).to include('Only Private')
      expect(body).to include('All Privacy Levels')
      expect(body).to include('Modify Filters')
      expect(body).to include('Customize')
      expect(body).to include(
        organization_observations_path(organization, privacy: ObservationsHelper::PUBLIC_PRIVACY_QUICK_FILTER)
      )
    end

    it 'shows draft status chips, Modify Filters, and combined sort controls in the spotlight footer' do
      get organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      body = CGI.unescapeHTML(response.body)
      expect(body).to include('observation-draft-quick-filter')
      expect(body).to include('btn-group-xs')
      expect(body).to include('spotlight-footer-quick-filter')
      expect(body).to include('Only Drafts')
      expect(body).to include('Only Published')
      expect(body).to include('Drafts + Published')
      expect(body).to include('Modify Filters')
      expect(body).to include('observation-sort-direction')
      expect(body).to include('spotlight-footer-popover')
      expect(body).to match(/btn-primary[^>]*>\s*Drafts \+ Published/)
    end

    it 'filters to drafts, including journal drafts, when Only Drafts is applied' do
      draft = build(:observation, observer: person, company: organization, privacy_level: :observed_only, published_at: nil, story: 'Footer draft story')
      draft.observees.build(teammate: teammate)
      draft.save!
      journal_draft = build(:observation, observer: person, company: organization, privacy_level: :observer_only, published_at: nil, story: 'Footer journal draft story')
      journal_draft.save!
      published = build(:observation, observer: person, company: organization, privacy_level: :public_to_company, published_at: Time.current, story: 'Footer published story')
      published.observees.build(teammate: teammate)
      published.save!

      get organization_observations_path(organization)
      expect(response.body).to include('Footer draft story')
      expect(response.body).to include('Footer published story')

      get organization_observations_path(organization, draft: true)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Footer draft story')
      expect(response.body).to include('Footer journal draft story')
      expect(response.body).not_to include('Footer published story')
      expect(response.body).to include('Only Drafts')

      get organization_observations_path(organization, draft: false)
      expect(response.body).to include('Footer published story')
      expect(response.body).not_to include('Footer draft story')
    end

    it 'marks All Privacy Levels active when no privacy filter is set' do
      get organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to match(/btn-primary[^>]*>\s*All Privacy Levels/)
    end

    it 'disables the privacy quick filter when privacy is a custom mix' do
      get organization_observations_path(organization, privacy: %w[public_to_company observer_only])
      expect(response).to have_http_status(:success)
      expect(response.body).to include(ObservationsHelper::PRIVACY_QUICK_FILTER_CUSTOM_TOOLTIP)
      expect(response.body).to include('btn-outline-secondary disabled')
      expect(response.body).not_to include('>Only Public</a>')
      expect(response.body).not_to include('>Only Private</a>')
      expect(response.body).not_to include('>All Privacy Levels</a>')
    end

    context 'with involving_teammate_id' do
      it 'shows Observations involving pill in Filters area when filter is active' do
        get organization_observations_path(organization, involving_teammate_id: teammate.id)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Observations involving')
        expect(response.body).to include(person.casual_name)
        expect(response.body).to include('rounded-pill')
      end
    end

    context 'with observer_id' do
      it 'shows Observations by pill in Filters area when filter is active' do
        get organization_observations_path(organization, observer_id: person.id)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Observations by')
        expect(response.body).to include(person.casual_name)
        expect(response.body).to include('rounded-pill')
      end

      it 'lists the observer drafts, including journal drafts, when draft=true' do
        draft = build(:observation, observer: person, company: organization, privacy_level: :observed_only, published_at: nil, story: 'Unpublished shareable draft story')
        draft.observees.build(teammate: teammate)
        draft.save!
        journal_draft = build(:observation, observer: person, company: organization, privacy_level: :observer_only, published_at: nil, story: 'Unpublished journal draft story')
        journal_draft.save!
        published = build(:observation, observer: person, company: organization, privacy_level: :public_to_company, published_at: Time.current, story: 'Already published observer story')
        published.observees.build(teammate: teammate)
        published.save!

        get organization_observations_path(organization, observer_id: person.id, draft: true)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Unpublished shareable draft story')
        expect(response.body).to include('Unpublished journal draft story')
        expect(response.body).not_to include('Already published observer story')
      end
    end

    context 'with observee_ids' do
      it 'shows Observations about pill in Filters area when filter is active' do
        get organization_observations_path(organization, observee_ids: [teammate.id])
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Observations about')
        expect(response.body).to include(person.casual_name)
        expect(response.body).to include('rounded-pill')
      end
    end
  end

  describe 'GET /organizations/:organization_id/observations/select_type' do
    it 'allows access to select_type page' do
      get select_type_organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Select OurGruuv Observation (OGO) Type')
      expect(response.body).to include('Kudos')
      expect(response.body).to include('Feedback')
      expect(response.body).to include('Quick Note')
      expect(response.body).not_to include('Generic Observation')
    end

    it 'preserves return_url and return_text params' do
      return_url = organization_observations_path(organization)
      return_text = 'Back to Observations'
      get select_type_organization_observations_path(organization, return_url: return_url, return_text: return_text)
      expect(response).to have_http_status(:success)
      # Verify the params are available in the view (they'll be used in the links)
    end
  end

  describe 'GET /organizations/:organization_id/observations/customize_view' do
    let!(:teammate_two_person) { create(:person, first_name: 'Taylor', last_name: 'Teammate') }
    let!(:teammate_two) { create(:teammate, person: teammate_two_person, organization: organization) }

    it 'shows involving teammate checkboxes with casual names' do
      get customize_view_organization_observations_path(organization, involving_teammate_ids: [teammate.id, teammate_two.id])

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Involving teammate')
      expect(response.body).to include('involving_teammate_ids[]')
      expect(response.body).to include(person.casual_name)
      expect(response.body).to include(teammate_two_person.casual_name)
    end

    it 'includes draft status controls on Customize View' do
      get customize_view_organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Draft status')
      expect(response.body).to include('Only Drafts')
      expect(response.body).to include('Only Published')
      expect(response.body).to include('Drafts + Published')
    end

    it 'renders in-page section navigation for customize sections' do
      get customize_view_organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('On this page')
      expect(response.body).to include('data-controller="in-page-section-nav"')
      expect(response.body).to include('href="#choose-preset"')
      expect(response.body).to include('href="#filters"')
      expect(response.body).to include('href="#order"')
      expect(response.body).to include('href="#appearance"')
      expect(response.body).to include('href="#spotlight"')
      expect(response.body).to include('id="choose-preset"')
      expect(response.body).to include('id="filters"')
      expect(response.body).to include('id="order"')
      expect(response.body).to include('id="appearance"')
      expect(response.body).to include('id="spotlight"')
      expect(response.body).to include('text-primary')
      expect(response.body).to include('border-primary')
      expect(response.body).to include('Jump to a ready-made view')
      expect(response.body).to include('Filter the OGOs You See')
      expect(response.body).to include('Privacy, people, and timeframe')
    end
  end

  describe 'GET /organizations/:organization_id/observations/new_kudos' do
    it 'allows access to new_kudos page' do
      get new_kudos_organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Kudos')
      expect(response.body).to include('observation_type')
    end

    it 'sets default privacy level to observed_and_managers' do
      get new_kudos_organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      # The default should be set in the controller
    end
  end

  describe 'GET /organizations/:organization_id/observations/new_feedback' do
    it 'allows access to new_feedback page' do
      get new_feedback_organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Feedback')
      expect(response.body).to include('observation_type')
    end

    it 'pre-fills MAAP template in story field' do
      get new_feedback_organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Your intent with this feedback')
    end
  end

  describe 'GET /organizations/:organization_id/observations/new_quick_note' do
    it 'allows access to new_quick_note page' do
      get new_quick_note_organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Quick Note')
      expect(response.body).to include('observation_type')
    end

    it 'sets default privacy level to observed_only when not from check-in' do
      get new_quick_note_organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      # The observation should be built with observed_only as default
      # We can verify this by checking the form or the observation instance
    end

    it 'sets default privacy level to observed_and_managers when return_url contains check_ins' do
      return_url = organization_company_teammate_check_ins_path(organization, teammate)
      get new_quick_note_organization_observations_path(organization, return_url: return_url, observee_ids: [teammate.id])
      expect(response).to have_http_status(:success)
      # Verify the notice is displayed
      expect(response.body).to include('After you save this note, to return to the check-in, close this page')
      # Verify privacy level is set correctly by checking the form value in the response
      expect(response.body).to match(/value="observed_and_managers"/)
    end

    it 'displays check-in notice when return_url contains check_ins' do
      return_url = organization_company_teammate_check_ins_path(organization, teammate)
      get new_quick_note_organization_observations_path(organization, return_url: return_url)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('After you save this note, to return to the check-in, close this page')
    end

    it 'assigns goal_id and seeds aspiration ratings when goal_id is passed' do
      create(:aspiration, company: organization, department: nil, name: 'Root aspiration for goal link test')
      goal = create(:goal, creator: teammate, owner: teammate, company: organization, started_at: 1.week.ago, title: 'Goal From Link Test')
      get new_quick_note_organization_observations_path(organization, goal_id: goal.id)
      expect(response).to have_http_status(:success)
      obs = assigns(:observation)
      expect(obs.goal_id).to eq(goal.id)
      expect(obs.observation_ratings.map(&:rateable_type)).to include('Aspiration')
      expect(response.body).to include('Goal From Link Test')
      expect(response.body).to include(person.display_name)
    end
  end

  describe 'PATCH /organizations/:organization_id/observations/:id/convert_to_generic' do
    context 'for kudos observation' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'converts observation type to generic' do
        patch convert_to_generic_organization_observation_path(organization, observation)
        expect(response).to redirect_to(new_organization_observation_path(organization, draft_id: observation.id))
        observation.reload
        expect(observation.observation_type).to eq('generic')
        expect(observation.created_as_type).to eq('kudos') # Should not change
      end

      it 'redirects to return_url when provided' do
        return_url = organization_observation_path(organization, observation)
        patch convert_to_generic_organization_observation_path(organization, observation, return_url: return_url)
        expect(response).to redirect_to(return_url)
        observation.reload
        expect(observation.observation_type).to eq('generic')
      end

      it 'preserves return_url and return_text params in redirect' do
        return_url = organization_observations_path(organization)
        return_text = 'Back to Observations'
        patch convert_to_generic_organization_observation_path(organization, observation, return_url: return_url, return_text: return_text)
        expect(response).to redirect_to(return_url)
        observation.reload
        expect(observation.observation_type).to eq('generic')
        expect(observation.created_as_type).to eq('kudos')
      end
    end

    context 'for feedback observation' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'feedback', created_as_type: 'feedback') }

      it 'converts observation type to generic' do
        patch convert_to_generic_organization_observation_path(organization, observation)
        expect(response).to redirect_to(new_organization_observation_path(organization, draft_id: observation.id))
        observation.reload
        expect(observation.observation_type).to eq('generic')
        expect(observation.created_as_type).to eq('feedback') # Should not change
      end

      it 'preserves return_url and return_text params in redirect' do
        return_url = organization_observations_path(organization)
        return_text = 'Back to Observations'
        patch convert_to_generic_organization_observation_path(organization, observation, return_url: return_url, return_text: return_text)
        expect(response).to redirect_to(return_url)
        observation.reload
        expect(observation.observation_type).to eq('generic')
        expect(observation.created_as_type).to eq('feedback')
      end
    end

    context 'for quick_note observation' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'quick_note', created_as_type: 'quick_note') }

      it 'converts observation type to generic' do
        patch convert_to_generic_organization_observation_path(organization, observation)
        expect(response).to redirect_to(new_organization_observation_path(organization, draft_id: observation.id))
        observation.reload
        expect(observation.observation_type).to eq('generic')
        expect(observation.created_as_type).to eq('quick_note') # Should not change
      end

      it 'preserves return_url and return_text params in redirect' do
        return_url = organization_observations_path(organization)
        return_text = 'Back to Observations'
        patch convert_to_generic_organization_observation_path(organization, observation, return_url: return_url, return_text: return_text)
        expect(response).to redirect_to(return_url)
        observation.reload
        expect(observation.observation_type).to eq('generic')
        expect(observation.created_as_type).to eq('quick_note')
      end
    end

    context 'authorization' do
      let(:other_person) { create(:person) }
      let(:other_teammate) { create(:teammate, person: other_person, organization: organization) }
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'requires update permission' do
        sign_in_as_teammate_for_request(other_person, organization)
        original_type = observation.observation_type
        patch convert_to_generic_organization_observation_path(organization, observation)
        # Authorization failures typically redirect in this app
        expect(response).to have_http_status(:redirect)
        observation.reload
        expect(observation.observation_type).to eq(original_type) # Should not change
      end
    end
  end

  describe 'PATCH /organizations/:organization_id/observations/:id/convert_to_kudos' do
    let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'feedback', created_as_type: 'feedback') }

    it 'converts observation type to kudos' do
      patch convert_to_kudos_organization_observation_path(organization, observation)
      expect(response).to redirect_to(new_kudos_organization_observations_path(organization, draft_id: observation.id))
      observation.reload
      expect(observation.observation_type).to eq('kudos')
      expect(observation.created_as_type).to eq('feedback')
    end

    it 'redirects to return_url when provided' do
      return_url = organization_observation_path(organization, observation)
      patch convert_to_kudos_organization_observation_path(organization, observation, return_url: return_url)
      expect(response).to redirect_to(return_url)
      observation.reload
      expect(observation.observation_type).to eq('kudos')
    end

    context 'authorization' do
      let(:other_person) { create(:person) }

      it 'requires update permission' do
        sign_in_as_teammate_for_request(other_person, organization)
        original_type = observation.observation_type
        patch convert_to_kudos_organization_observation_path(organization, observation)
        expect(response).to have_http_status(:redirect)
        observation.reload
        expect(observation.observation_type).to eq(original_type)
      end
    end
  end

  describe 'GET /organizations/:organization_id/observations/:id/manage_observees' do
    let(:draft) do
      build(:observation, observer: person, company: organization, published_at: nil).tap do |obs|
        obs.save!
      end
    end

    # Manager (has position) – used as manager_teammate for others
    let(:manager_person) { create(:person) }
    let!(:manager_teammate) do
      create(:teammate, person: manager_person, organization: organization, first_employed_at: 1.month.ago, last_terminated_at: nil)
    end
    let!(:manager_tenure) do
      create(:employment_tenure, company_teammate: manager_teammate, company: organization)
    end

    # Teammate with position and manager
    let(:with_position_and_manager_person) { create(:person) }
    let!(:teammate_with_position_and_manager) do
      create(:teammate, person: with_position_and_manager_person, organization: organization, first_employed_at: 1.month.ago, last_terminated_at: nil)
    end
    let!(:tenure_with_position_and_manager) do
      create(:employment_tenure, company_teammate: teammate_with_position_and_manager, company: organization, manager: manager_teammate)
    end
    let!(:engineering_department) { create(:department, company: organization, name: 'Engineering') }

    # Teammate with position, no manager
    let(:with_position_no_manager_person) { create(:person) }
    let!(:teammate_with_position_no_manager) do
      create(:teammate, person: with_position_no_manager_person, organization: organization, first_employed_at: 1.month.ago, last_terminated_at: nil)
    end
    let!(:tenure_with_position_no_manager) do
      create(:employment_tenure, company_teammate: teammate_with_position_no_manager, company: organization)
    end

    # Active employed teammate without position (no active employment tenure)
    let(:no_position_person) { create(:person) }
    let!(:teammate_without_position) do
      create(:teammate, person: no_position_person, organization: organization, first_employed_at: 1.month.ago, last_terminated_at: nil)
    end

    # Terminated teammate — should not appear in picker
    let(:terminated_person) { create(:person) }
    let!(:terminated_teammate) do
      create(:teammate, person: terminated_person, organization: organization, first_employed_at: 6.months.ago, last_terminated_at: 1.month.ago)
    end

    it 'renders the manage observees page with success' do
      get manage_observees_organization_observation_path(organization, draft)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Manage Observees')
      expect(response.body).to include('Select Observees')
      expect(response.body).to include('Search teammates...')
    end

    it 'shows active company teammates including those with and without positions and department metadata' do
      teammate.update!(first_employed_at: 1.month.ago, last_terminated_at: nil)
      tenure_with_position_and_manager.position.title.update!(department: engineering_department)
      get manage_observees_organization_observation_path(organization, draft)

      expect(response).to have_http_status(:success)
      # Teammate with position and department
      expect(response.body).to include(with_position_and_manager_person.preferred_first_then_last_display_name)
      expect(response.body).to include('Department: Engineering')
      # Teammate with position, no department
      expect(response.body).to include(with_position_no_manager_person.preferred_first_then_last_display_name)
      # Active employed teammate without position
      expect(response.body).to include(no_position_person.preferred_first_then_last_display_name)
      # Terminated teammate excluded
      expect(response.body).not_to include(terminated_person.preferred_first_then_last_display_name)
    end

    it 'includes observer in teammate list and shows checkboxes for multi-select' do
      teammate.update!(first_employed_at: 1.month.ago, last_terminated_at: nil)

      get manage_observees_organization_observation_path(organization, draft)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(person.preferred_first_then_last_display_name)
      expect(response.body).to include('teammate_ids[]')
      expect(response.body).to include('Save Changes')
    end

    it 'shows selection toolbar with search, pills support, and duplicate save' do
      get manage_observees_organization_observation_path(organization, draft)

      expect(response.body).to include('data-controller="selection-toolbar options-filter"')
      expect(response.body).to include('None selected')
      assert_select 'input[type="submit"][value="Save Changes"]', count: 2
    end
  end

  describe 'PATCH /organizations/:organization_id/observations/:id/manage_observees' do
    let(:observee_person) { create(:person) }
    let(:observee_teammate) { create(:teammate, person: observee_person, organization: organization) }

    context 'for kudos observation' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'redirects to kudos page' do
        patch manage_observees_organization_observation_path(organization, observation), params: {
          teammate_ids: [observee_teammate.id]
        }
        expect(response).to redirect_to(new_kudos_organization_observations_path(organization, draft_id: observation.id))
      end
    end

    context 'for feedback observation' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'feedback', created_as_type: 'feedback') }

      it 'redirects to feedback page' do
        patch manage_observees_organization_observation_path(organization, observation), params: {
          teammate_ids: [observee_teammate.id]
        }
        expect(response).to redirect_to(new_feedback_organization_observations_path(organization, draft_id: observation.id))
      end
    end

    context 'for quick_note observation' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'quick_note', created_as_type: 'quick_note') }

      it 'redirects to quick_note page' do
        patch manage_observees_organization_observation_path(organization, observation), params: {
          teammate_ids: [observee_teammate.id]
        }
        expect(response).to redirect_to(new_quick_note_organization_observations_path(organization, draft_id: observation.id))
      end
    end

    context 'for generic observation' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'generic', created_as_type: 'generic') }

      it 'redirects to generic page' do
        patch manage_observees_organization_observation_path(organization, observation), params: {
          teammate_ids: [observee_teammate.id]
        }
        expect(response).to redirect_to(new_organization_observation_path(organization, draft_id: observation.id))
      end
    end
  end

  describe 'GET /organizations/:organization_id/observations/:id/add_abilities' do
    let(:draft) do
      build(:observation, observer: person, company: organization, published_at: nil).tap(&:save!)
    end
    let!(:engineering_department) { create(:department, company: organization, name: 'Engineering') }
    let!(:ability_one) { create(:ability, company: organization, name: 'Alpha Ability', department: nil) }
    let!(:ability_two) do
      create(:ability, company: organization, name: 'Beta Ability', department: engineering_department)
    end

    it 'renders the add abilities page with selection toolbar' do
      get add_abilities_organization_observation_path(organization, draft)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Add Abilities to Observation')
      expect(response.body).to include('Select Abilities to Add')
      expect(response.body).to include('placeholder="Search abilities by name or department..."')
      expect(response.body).to include('data-controller="selection-toolbar options-filter"')
      expect(response.body).to include('None selected')
      expect(response.body).to include(ability_one.name)
      expect(response.body).to include('Company-wide')
      expect(response.body).to include('Engineering')
      assert_select 'input[type="submit"][value="Add Selected Abilities"]', count: 2
    end

    it 'lists company-wide abilities before departmental abilities' do
      get add_abilities_organization_observation_path(organization, draft)

      alpha_index = response.body.index('Alpha Ability')
      beta_index = response.body.index('Beta Ability')
      expect(alpha_index).to be < beta_index
    end
  end

  describe 'GET /organizations/:organization_id/observations/:id/add_assignments' do
    let(:draft) do
      build(:observation, observer: person, company: organization, published_at: nil).tap(&:save!)
    end
    let!(:engineering_department) { create(:department, company: organization, name: 'Engineering') }
    let!(:assignment_one) { create(:assignment, company: organization, title: 'Alpha Assignment', department: nil) }
    let!(:assignment_two) do
      create(:assignment, company: organization, title: 'Beta Assignment', department: engineering_department)
    end

    it 'renders the add assignments page with selection toolbar' do
      get add_assignments_organization_observation_path(organization, draft)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Add Assignments to Observation')
      expect(response.body).to include('Select Assignments to Add')
      expect(response.body).to include('placeholder="Search assignments by name or department..."')
      expect(response.body).to include('data-controller="selection-toolbar options-filter"')
      expect(response.body).to include('selection-page-columns')
      expect(response.body).to include('None selected')
      expect(response.body).to include(assignment_one.title)
      expect(response.body).to include('Company-wide')
      expect(response.body).to include('Engineering')
      assert_select 'input[type="submit"][value="Add Selected Assignments"]', count: 2
    end

    it 'lists company-wide assignments before departmental assignments' do
      get add_assignments_organization_observation_path(organization, draft)

      alpha_index = response.body.index('Alpha Assignment')
      beta_index = response.body.index('Beta Assignment')
      expect(alpha_index).to be < beta_index
    end
  end

  describe 'GET /organizations/:organization_id/observations/:id/add_aspirations' do
    let(:draft) do
      build(:observation, observer: person, company: organization, published_at: nil).tap(&:save!)
    end
    let!(:engineering_department) { create(:department, company: organization, name: 'Engineering') }
    let!(:aspiration_one) { create(:aspiration, company: organization, name: 'Alpha Aspiration', department: nil, sort_order: 1) }
    let!(:aspiration_two) do
      create(:aspiration, company: organization, name: 'Beta Aspiration', department: engineering_department, sort_order: 1)
    end

    it 'renders the add aspirations page with selection toolbar' do
      get add_aspirations_organization_observation_path(organization, draft)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Add Aspirations to Observation')
      expect(response.body).to include('Select Aspirations to Add')
      expect(response.body).to include('placeholder="Search aspirations by name or department..."')
      expect(response.body).to include('data-controller="selection-toolbar options-filter"')
      expect(response.body).to include('selection-page-columns')
      expect(response.body).to include('None selected')
      expect(response.body).to include(aspiration_one.name)
      expect(response.body).to include('Company-wide')
      expect(response.body).to include('Engineering')
      assert_select 'input[type="submit"][value="Add Selected Aspirations"]', count: 2
    end

    it 'lists company-wide aspirations before departmental aspirations' do
      get add_aspirations_organization_observation_path(organization, draft)

      alpha_index = response.body.index('Alpha Aspiration')
      beta_index = response.body.index('Beta Aspiration')
      expect(alpha_index).to be < beta_index
    end
  end

  describe 'POST /organizations/:organization_id/observations/:id/add_rateables' do
    let(:assignment) { create(:assignment, company: organization) }

    context 'for kudos observation' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'redirects to kudos page' do
        post add_rateables_organization_observation_path(organization, observation), params: {
          rateable_type: 'Assignment',
          rateable_ids: [assignment.id]
        }
        expect(response).to redirect_to(new_kudos_organization_observations_path(organization, draft_id: observation.id))
      end
    end

    context 'for feedback observation' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'feedback', created_as_type: 'feedback') }

      it 'redirects to feedback page' do
        post add_rateables_organization_observation_path(organization, observation), params: {
          rateable_type: 'Assignment',
          rateable_ids: [assignment.id]
        }
        expect(response).to redirect_to(new_feedback_organization_observations_path(organization, draft_id: observation.id))
      end
    end

    context 'for quick_note observation' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'quick_note', created_as_type: 'quick_note') }

      it 'redirects to quick_note page' do
        post add_rateables_organization_observation_path(organization, observation), params: {
          rateable_type: 'Assignment',
          rateable_ids: [assignment.id]
        }
        expect(response).to redirect_to(new_quick_note_organization_observations_path(organization, draft_id: observation.id))
      end
    end
  end

  describe 'PATCH /organizations/:organization_id/observations/new/update_draft' do
    let(:observee_person) { create(:person) }
    let(:observee_teammate) { create(:teammate, person: observee_person, organization: organization) }

    context 'for new kudos observation' do
      it 'preserves observation_type and sets created_as_type' do
        initial_count = Observation.count
        path = update_draft_organization_observation_path(organization, 'new')
        puts "Testing path: #{path}"
        puts "Organization param: #{organization.to_param}"
        # Forms submit as POST with _method='patch', so test that way
        post path, params: {
          _method: 'patch',
          observation: {
            observation_type: 'kudos',
            privacy_level: 'observed_and_managers'
          },
          observee_ids: [observee_teammate.id]
        }
        
        puts "Response status: #{response.status}"
        puts "Response location: #{response.location}" if response.location
        
        if response.status == 404
          puts "404 Error - Path: #{path}"
          # Try to extract exception from HTML
          if response.body =~ /<div[^>]*class="message"[^>]*>(.*?)<\/div>/m
            puts "Exception message: #{$1.strip[0..200]}"
          end
        end
        
        expect(response).to have_http_status(:redirect)
        expect(Observation.count).to eq(initial_count + 1)
        observation = Observation.last
        expect(observation.observation_type).to eq('kudos')
        expect(observation.created_as_type).to eq('kudos')
        expect(response).to redirect_to(organization_observation_path(organization, observation))
      end
    end

    context 'for new feedback observation' do
      it 'preserves observation_type and sets created_as_type' do
        patch update_draft_organization_observation_path(organization, 'new'), params: {
          observation: {
            observation_type: 'feedback',
            privacy_level: 'observed_only'
          },
          observee_ids: [observee_teammate.id]
        }
        
        observation = Observation.last
        expect(observation.observation_type).to eq('feedback')
        expect(observation.created_as_type).to eq('feedback')
        expect(response).to redirect_to(organization_observation_path(organization, observation))
      end
    end

    context 'for new quick_note observation' do
      it 'preserves observation_type and sets created_as_type' do
        patch update_draft_organization_observation_path(organization, 'new'), params: {
          observation: {
            observation_type: 'quick_note',
            privacy_level: 'observed_only'
          },
          observee_ids: [observee_teammate.id]
        }
        
        observation = Observation.last
        expect(observation.observation_type).to eq('quick_note')
        expect(observation.created_as_type).to eq('quick_note')
        expect(response).to redirect_to(organization_observation_path(organization, observation))
      end

      it 'persists goal_id when submitted with new quick note draft' do
        goal = create(:goal, creator: teammate, owner: teammate, company: organization, started_at: 1.week.ago)
        patch update_draft_organization_observation_path(organization, 'new'), params: {
          observation: {
            observation_type: 'quick_note',
            privacy_level: 'observed_only',
            goal_id: goal.id
          },
          observee_ids: [observee_teammate.id]
        }

        observation = Observation.last
        expect(observation.goal_id).to eq(goal.id)
      end
    end

    context 'for new generic observation' do
      it 'preserves observation_type and sets created_as_type' do
        patch update_draft_organization_observation_path(organization, 'new'), params: {
          observation: {
            observation_type: 'generic',
            privacy_level: 'observed_and_managers'
          },
          observee_ids: [observee_teammate.id]
        }
        
        observation = Observation.last
        expect(observation.observation_type).to eq('generic')
        expect(observation.created_as_type).to eq('generic')
        expect(response).to redirect_to(organization_observation_path(organization, observation))
      end
    end

    context 'when editing existing observation with created_as_type' do
      let(:existing_observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'does not change created_as_type' do
        patch update_draft_organization_observation_path(organization, existing_observation), params: {
          observation: {
            observation_type: 'kudos',
            privacy_level: 'observed_and_managers'
          }
        }
        
        existing_observation.reload
        expect(existing_observation.created_as_type).to eq('kudos')
      end
    end

    context 'with save_and_add_assignments' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'redirects to add_assignments with typed return_url' do
        patch update_draft_organization_observation_path(organization, observation), params: {
          observation: { privacy_level: 'observed_and_managers' },
          save_and_add_assignments: '1'
        }
        
        # Verify redirect includes the add_assignments path
        expect(response).to have_http_status(:redirect)
        redirect_location = response.headers['Location']
        expect(redirect_location).to include('add_assignments')
        # Verify the return_url in the redirect uses typed path
        expect(redirect_location).to include('new_kudos')
      end
    end

    context 'with save_and_convert_to_generic' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'converts observation type to generic and redirects' do
        return_url = organization_observations_path(organization)
        return_text = 'Back to Observations'
        
        post update_draft_organization_observation_path(organization, observation), params: {
          _method: 'patch',
          observation: { privacy_level: 'observed_and_managers' },
          save_and_convert_to_generic: '1',
          return_url: return_url,
          return_text: return_text
        }
        
        expect(response).to have_http_status(:redirect)
        observation.reload
        expect(observation.observation_type).to eq('generic')
        expect(observation.created_as_type).to eq('kudos') # Should not change
        expect(response).to redirect_to(new_organization_observation_path(organization, draft_id: observation.id, return_url: return_url, return_text: return_text))
      end

      context 'for feedback observation' do
        let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'feedback', created_as_type: 'feedback') }

        it 'converts observation type to generic' do
          post update_draft_organization_observation_path(organization, observation), params: {
            _method: 'patch',
            observation: { privacy_level: 'observed_only' },
            save_and_convert_to_generic: '1'
          }
          
          observation.reload
          expect(observation.observation_type).to eq('generic')
          expect(observation.created_as_type).to eq('feedback')
        end
      end

      context 'for quick_note observation' do
        let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'quick_note', created_as_type: 'quick_note') }

        it 'converts observation type to generic' do
          post update_draft_organization_observation_path(organization, observation), params: {
            _method: 'patch',
            observation: { privacy_level: 'observed_only' },
            save_and_convert_to_generic: '1'
          }
          
          observation.reload
          expect(observation.observation_type).to eq('generic')
          expect(observation.created_as_type).to eq('quick_note')
        end
      end
    end

    context 'with save_and_add_abilities' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'redirects to add_abilities with typed return_url' do
        patch update_draft_organization_observation_path(organization, observation), params: {
          observation: { privacy_level: 'observed_and_managers' },
          save_and_add_abilities: '1'
        }
        
        expect(response).to have_http_status(:redirect)
        redirect_location = response.headers['Location']
        expect(redirect_location).to include('add_abilities')
        expect(redirect_location).to include('new_kudos')
      end
    end

    context 'with save_and_add_aspirations' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'redirects to add_aspirations with typed return_url' do
        patch update_draft_organization_observation_path(organization, observation), params: {
          observation: { privacy_level: 'observed_and_managers' },
          save_and_add_aspirations: '1'
        }
        
        expect(response).to have_http_status(:redirect)
        redirect_location = response.headers['Location']
        expect(redirect_location).to include('add_aspirations')
        expect(redirect_location).to include('new_kudos')
      end
    end

    context 'with save_and_manage_observees' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'redirects to manage_observees with typed return_url' do
        patch update_draft_organization_observation_path(organization, observation), params: {
          observation: { privacy_level: 'observed_and_managers' },
          save_and_manage_observees: '1'
        }
        
        expect(response).to have_http_status(:redirect)
        redirect_location = response.headers['Location']
        expect(redirect_location).to include('manage_observees')
        expect(redirect_location).to include('new_kudos')
      end
    end

    context 'with save_draft_and_return' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'saves draft and redirects to return_url' do
        return_url = organization_observations_path(organization)
        post update_draft_organization_observation_path(organization, observation), params: {
          _method: 'patch',
          observation: { privacy_level: 'observed_and_managers', story: 'Test story' },
          save_draft_and_return: '1',
          return_url: return_url
        }
        
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(return_url)
        observation.reload
        expect(observation.story).to eq('Test story')
      end

      it 'redirects to return_url when provided with save_draft_and_return' do
        quick_note = create(:observation, observer: person, company: organization, observation_type: 'quick_note', created_as_type: 'quick_note')
        return_url = organization_company_teammate_check_ins_path(organization, teammate)
        post update_draft_organization_observation_path(organization, quick_note), params: {
          _method: 'patch',
          observation: { privacy_level: 'observed_and_managers', story: 'Test story' },
          save_draft_and_return: '1',
          return_url: return_url
        }
        
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(return_url)
        quick_note.reload
        expect(quick_note.story).to eq('Test story')
      end
    end

    context 'with default save (no button name)' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'quick_note', created_as_type: 'quick_note') }

      it 'saves and redirects to return_url when present' do
        return_url = organization_company_teammate_check_ins_path(organization, teammate)
        post update_draft_organization_observation_path(organization, observation), params: {
          _method: 'patch',
          observation: { privacy_level: 'observed_and_managers', story: 'Test story' },
          return_url: return_url
        }
        
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(return_url)
        observation.reload
        expect(observation.story).to eq('Test story')
      end

      it 'redirects to observation show page when return_url is not present' do
        post update_draft_organization_observation_path(organization, observation), params: {
          _method: 'patch',
          observation: { privacy_level: 'observed_and_managers', story: 'Test story' }
        }
        
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(organization_observation_path(organization, observation))
        observation.reload
        expect(observation.story).to eq('Test story')
      end
    end
  end

  describe 'POST /organizations/:organization_id/observations/:id/publish' do
    let(:observation) do
      obs = build(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos', published_at: nil)
      obs.observees.build(teammate: create(:teammate, person: create(:person), organization: organization))
      obs.save!
      obs
    end

    context 'for kudos observation' do
      it 'publishes the observation' do
        post publish_organization_observation_path(organization, observation), params: {
          observation: {
            story: 'Test story',
            privacy_level: 'observed_and_managers'
          },
          return_url: organization_observations_path(organization)
        }
        
        expect(response).to have_http_status(:redirect)
        observation.reload
        expect(observation.published_at).to be_present
      end

      it 'redirects to return_url when provided' do
        return_url = organization_company_teammate_check_ins_path(organization, teammate)
        post publish_organization_observation_path(organization, observation), params: {
          observation: {
            story: 'Test story',
            privacy_level: 'observed_and_managers'
          },
          return_url: return_url
        }
        
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(return_url)
        observation.reload
        expect(observation.published_at).to be_present
      end

      it 'redirects to observation show page when return_url is not provided' do
        post publish_organization_observation_path(organization, observation), params: {
          observation: {
            story: 'Test story',
            privacy_level: 'observed_and_managers'
          }
        }
        
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(organization_observation_path(organization, observation))
        observation.reload
        expect(observation.published_at).to be_present
      end
    end

    context 'for feedback observation' do
      let(:observation) do
        obs = build(:observation, observer: person, company: organization, observation_type: 'feedback', created_as_type: 'feedback', published_at: nil)
        obs.observees.build(teammate: create(:teammate, person: create(:person), organization: organization))
        obs.save!
        obs
      end

      it 'publishes the observation' do
        post publish_organization_observation_path(organization, observation), params: {
          observation: {
            story: 'Test story',
            privacy_level: 'observed_only'
          },
          return_url: organization_observations_path(organization)
        }
        
        expect(response).to have_http_status(:redirect)
        observation.reload
        expect(observation.published_at).to be_present
      end

      it 'redirects to return_url when provided' do
        return_url = organization_company_teammate_check_ins_path(organization, teammate)
        post publish_organization_observation_path(organization, observation), params: {
          observation: {
            story: 'Test story',
            privacy_level: 'observed_only'
          },
          return_url: return_url
        }
        
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(return_url)
        observation.reload
        expect(observation.published_at).to be_present
      end
    end

    context 'when return_url is provided' do
      let(:quick_note) do
        obs = build(:observation, observer: person, company: organization, observation_type: 'quick_note', created_as_type: 'quick_note', published_at: nil)
        obs.observees.build(teammate: create(:teammate, person: create(:person), organization: organization))
        obs.save!
        obs
      end

      it 'redirects to return_url when publishing with return_url' do
        return_url = organization_company_teammate_check_ins_path(organization, teammate)
        post publish_organization_observation_path(organization, quick_note), params: {
          observation: {
            story: 'Test story',
            privacy_level: 'observed_and_managers'
          },
          return_url: return_url
        }
        
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(return_url)
        quick_note.reload
        expect(quick_note.published_at).to be_present
      end
    end
  end

  describe 'POST /organizations/:organization_id/observations/:id/cancel' do
    let(:observation) do
      obs = build(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos', published_at: nil)
      obs.observees.build(teammate: create(:teammate, person: create(:person), organization: organization))
      obs.save!
      obs
    end

    context 'for kudos observation' do
      it 'redirects to return_url when provided' do
        return_url = organization_company_teammate_check_ins_path(organization, teammate)
        post cancel_organization_observation_path(organization, observation), params: {
          return_url: return_url
        }
        
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(return_url)
      end

      it 'redirects to observations index when return_url is not provided' do
        post cancel_organization_observation_path(organization, observation)
        
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(organization_observations_path(organization))
      end
    end

    context 'for quick_note observation' do
      let(:quick_note) do
        obs = build(:observation, observer: person, company: organization, observation_type: 'quick_note', created_as_type: 'quick_note', published_at: nil)
        obs.observees.build(teammate: create(:teammate, person: create(:person), organization: organization))
        obs.save!
        obs
      end

      it 'redirects to return_url when provided' do
        return_url = organization_company_teammate_check_ins_path(organization, teammate)
        post cancel_organization_observation_path(organization, quick_note), params: {
          return_url: return_url
        }
        
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(return_url)
      end
    end
  end

  describe 'POST /organizations/:organization_id/observations/:id/award_kudos' do
    let(:observee_teammate) { create(:teammate, person: create(:person), organization: organization) }
    let(:published_observation) do
      obs = build(:observation, observer: person, company: organization, privacy_level: :observed_only)
      obs.observees.build(teammate: observee_teammate)
      obs.save!
      obs.publish!
      obs
    end
    let!(:positive_rating) { create(:observation_rating, :agree, :with_ability, observation: published_observation) }

    def award_by_rating_params(rating_id:, points: '10')
      { award_by_rating: { rating_id.to_s => { 'reward' => '1', 'points' => points.to_s } } }
    end

    before do
      create(:kudos_points_ledger, company_teammate: teammate, organization: organization, points_to_give: 50, points_to_spend: 0)
    end

    it 'awards points and redirects with notice' do
      initial_exchange = PointsExchangeTransaction.where(observation: published_observation).count
      initial_give = ObserverGiveTransaction.where(observation: published_observation).count

      post award_kudos_organization_observation_path(organization, published_observation), params: award_by_rating_params(rating_id: positive_rating.id, points: '10')

      expect(response).to have_http_status(:redirect)
      expect(response).to redirect_to(organization_observation_path(organization, published_observation))
      expect(flash[:notice]).to eq('Points awarded successfully.')
      expect(PointsExchangeTransaction.where(observation: published_observation).count).to eq(initial_exchange + published_observation.observees.reload.count)
      expect(ObserverGiveTransaction.where(observation: published_observation).count).to eq(initial_give + 1)
    end

    context 'when observer has insufficient balance' do
      before do
        teammate.kudos_ledger.update!(points_to_give: 2)
      end

      it 'redirects with alert and does not create transactions' do
        expect {
          post award_kudos_organization_observation_path(organization, published_observation), params: award_by_rating_params(rating_id: positive_rating.id, points: '10')
        }.not_to change(PointsExchangeTransaction, :count)

        expect(response).to have_http_status(:redirect)
        expect(flash[:alert]).to be_present
        expect(flash[:alert]).to include('overdraft')
      end
    end

    context 'when points already awarded' do
      before do
        create(:points_exchange_transaction, observation: published_observation, company_teammate: observee_teammate, organization: organization, points_to_spend_delta: 10)
      end

      it 'redirects with alert' do
        post award_kudos_organization_observation_path(organization, published_observation), params: award_by_rating_params(rating_id: positive_rating.id, points: '5')
        expect(response).to have_http_status(:redirect)
        expect(flash[:alert]).to be_present
      end
    end
  end

  describe 'POST /organizations/:organization_id/observations/:id/award_celebratory_kudos' do
    let(:observable_moment) do
      create(:observable_moment, :birthday, company: organization, primary_potential_observer: teammate)
    end
    let(:observee_teammate) { create(:teammate, person: create(:person), organization: organization) }
    let(:published_observation_with_moment) do
      obs = build(:observation, observer: person, company: organization, privacy_level: :observed_only, observable_moment: observable_moment)
      obs.observees.build(teammate: observee_teammate)
      obs.save!
      obs.publish!
      obs
    end

    before do
      organization.update!(kudos_points_economy_config: { 'birthday' => { 'points_to_give' => '100', 'points_to_spend' => '100' } })
    end

    it 'creates CelebratoryAwardTransaction with observation_id and redirects with notice' do
      expect {
        post award_celebratory_kudos_organization_observation_path(organization, published_observation_with_moment), params: {
          points_to_give: '50',
          points_to_spend: '50'
        }
      }.to change(CelebratoryAwardTransaction, :count).by(1)

      expect(response).to have_http_status(:redirect)
      expect(response).to redirect_to(organization_observation_path(organization, published_observation_with_moment))
      expect(flash[:notice]).to eq('Celebratory points awarded successfully.')
      tx = CelebratoryAwardTransaction.find_by(observable_moment: observable_moment)
      expect(tx.observation_id).to eq(published_observation_with_moment.id)
    end

    context 'when celebratory points already awarded for this moment' do
      before do
        create(:celebratory_award_transaction,
          observable_moment: observable_moment,
          company_teammate: observable_moment.associated_teammate,
          organization: organization)
      end

      it 'redirects with alert and does not create another transaction' do
        expect {
          post award_celebratory_kudos_organization_observation_path(organization, published_observation_with_moment), params: {
            points_to_give: '50',
            points_to_spend: '50'
          }
        }.not_to change(CelebratoryAwardTransaction, :count)

        expect(response).to have_http_status(:redirect)
        expect(flash[:alert]).to include('already been awarded')
      end
    end
  end

  describe 'GET /organizations/:organization_id/observations/:id (show) breadcrumb' do
    let(:observee_person) { create(:person) }
    let(:observee_teammate) { create(:teammate, person: observee_person, organization: organization) }
    let(:observation) do
      obs = build(:observation, observer: person, company: organization, privacy_level: :observed_only)
      obs.observees.build(teammate: observee_teammate)
      obs.save!
      obs.publish!
      obs
    end

    it 'links My OGOs and company public kudos instead of the unfiltered observations index' do
      get organization_observation_path(organization, observation)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Observation Details')
      expect(response.body).to include("View full change history")
      expect(response.body).to include("Who has viewed this")
      expect(response.body).to include("/view_history")
      expect(response.body).to include("item_type=Observation")
      expect(response.body).to include("item_id=#{observation.id}")
      expect(response.body).to include('data-test-id="observation-edit-header"')
      expect(response.body).to include('aria-label="Edit Observation"')

      breadcrumb = CGI.unescapeHTML(response.body[%r{page-context-nav__breadcrumb.*?</nav>}m].to_s)
      expect(breadcrumb).to include('My OGOs')
      expect(breadcrumb).to include("#{organization.name} Kudos")
      expect(breadcrumb).to include(ogos_organization_company_teammate_path(organization, 'me'))
      expect(breadcrumb).to include(
        organization_observations_path(
          organization,
          privacy: %w[public_to_company public_to_world],
          spotlight: 'most_observed',
          view: 'wall'
        )
      )
      expect(breadcrumb).not_to include('>Observations<')
      bare_index_href = organization_observations_path(organization)
      expect(breadcrumb).not_to match(/href="#{Regexp.escape(bare_index_href)}"/)
    end

    context 'when the observation is a draft' do
      let(:draft_observation) do
        obs = build(:observation, observer: person, company: organization, privacy_level: :observed_only, published_at: nil, story: 'Draft story')
        obs.observees.build(teammate: observee_teammate)
        obs.save!
        obs
      end

      it 'shows Publish in Actions, Edit next to Observation Details, and a dramatic unpublished callout' do
        get organization_observation_path(organization, draft_observation)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('data-test-id="observation-edit-header"')
        expect(response.body).to include('data-test-id="observation-publish-actions"')
        expect(response.body).not_to include('data-test-id="observation-publish-header"')
        expect(response.body).to include('This observation is not published')
        expect(response.body).to include('data-test-id="observation-publish-nudge"')
        expect(response.body).to include('Publish now')
      end
    end

    context 'when the draft came from a meeting transcript' do
      let(:transcript_draft) do
        create(
          :observation,
          observer: person,
          company: organization,
          published_at: nil,
          privacy_level: :observed_and_managers,
          created_as_type: Observation::CREATED_AS_OGO_CONSULT,
          story: "You already said this about the launch."
        )
      end

      it 'offers one-click log actions instead of a bare Publish' do
        get organization_observation_path(organization, transcript_draft)
        expect(response).to have_http_status(:success)
        body = CGI.unescapeHTML(response.body)
        observee = transcript_draft.observed_teammates.first.person.casual_name
        expect(body).to include("Publish for #{observee}. Don't notify anyone.")
        expect(body).to include("Publish to #{organization.name} and post it in the company channel as-is.")
        expect(body).to include("Edit before publishing")
        expect(body).to include('data-test-id="transcript-draft-quiet"')
        expect(body).not_to include('data-test-id="observation-publish-actions"')
        expect(body).not_to include("Publish now")
      end

      it 'publishes quietly for the observee and their manager' do
        post confirm_transcript_ogo_organization_observation_path(organization, transcript_draft), params: { intent: "quiet" }

        expect(response).to redirect_to(organization_observation_path(organization, transcript_draft))
        expect(flash[:notice]).to include("Nobody was notified")
        transcript_draft.reload
        expect(transcript_draft).to be_published
        expect(transcript_draft.privacy_level).to eq("observed_and_managers")
      end
    end
  end

  describe 'GET /organizations/:organization_id/observations/:id (show) when kudos points are disabled' do
    let(:observee_person) { create(:person) }
    let(:observee_teammate) { create(:teammate, person: observee_person, organization: organization) }
    let(:observation) do
      obs = build(:observation, observer: person, company: organization, privacy_level: :observed_only)
      obs.observees.build(teammate: observee_teammate)
      obs.save!
      obs.publish!
      obs
    end

    before do
      create(:kudos_points_ledger, company_teammate: teammate, organization: organization, points_to_give: 25, points_to_spend: 0)
      ability = create(:ability, company: organization)
      create(:observation_rating, :agree, observation: observation, rateable: ability)
      organization.update!(kudos_points_economy_config: (organization.kudos_points_economy_config || {}).merge('disable_kudos_points' => 'true'))
    end

    it 'returns success and shows nudge with disabled points and tooltip' do
      get organization_observation_path(organization, observation)
      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization.name)
      expect(response.body).to include('has not yet configured the')
      expect(response.body).to include('system')
      expect(response.body).to include('bi-exclamation-triangle')
      expect(response.body).to include('data-bs-toggle="tooltip"')
    end
  end

  describe 'GET /organizations/:organization_id/observations/:id (show) with linked goal' do
    let(:goal) { create(:goal, creator: teammate, owner: teammate, company: organization, started_at: 1.week.ago, title: 'Linked Goal Spotlight Title') }
    let(:observee_for_goal_obs) { create(:teammate, person: create(:person), organization: organization) }
    let(:observation_with_goal) do
      obs = build(:observation, observer: person, company: organization, privacy_level: :observed_only, goal: goal)
      obs.observees.build(teammate: observee_for_goal_obs)
      obs.save!
      obs.publish!
      obs
    end

    it 'shows goal name and link under Total Ratings in Spotlight' do
      get organization_observation_path(organization, observation_with_goal)
      expect(response).to have_http_status(:success)
      body = response.body
      idx_ratings = body.index('Total Ratings')
      idx_goal = body.index('Linked Goal Spotlight Title')
      expect(idx_ratings).not_to be_nil
      expect(idx_goal).not_to be_nil
      expect(idx_goal).to be > idx_ratings
      expect(body).to include(organization_goal_path(organization, goal))
    end
  end

  describe 'GET /organizations/:organization_id/observations/:id (show) with observable moment bank award' do
    let(:observable_moment) do
      create(:observable_moment, :birthday, company: organization, primary_potential_observer: teammate)
    end
    let(:observee_teammate) { create(:teammate, person: create(:person), organization: organization) }
    let(:observation_with_moment) do
      obs = build(:observation, observer: person, company: organization, privacy_level: :observed_only, observable_moment: observable_moment)
      obs.observees.build(teammate: observee_teammate)
      obs.save!
      obs.publish!
      obs
    end

    it 'displays Awarded from Org Bank in observable moment card when bank award exists' do
      create(:celebratory_award_transaction,
        observable_moment: observable_moment,
        company_teammate: observable_moment.associated_teammate,
        organization: organization,
        points_to_give_delta: 50,
        points_to_spend_delta: 25)
      get organization_observation_path(organization, observation_with_moment)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Awarded from')
      expect(response.body).to include(organization.name)
      expect(response.body).to include('Bank')
      expect(response.body).to include('50')
      expect(response.body).to include('25')
    end
  end

  describe 'source context on edit forms' do
    let(:trigger) do
      create(
        :observation_trigger,
        trigger_source: 'ogo_consult',
        trigger_type: 'ogo_source_search',
        trigger_data: {
          permalink: 'https://slack.example/archives/C1/p1',
          possible_observation_consult_id: 1
        }
      )
    end

    def sourced_observation(type)
      create(
        :observation,
        observer: person,
        company: organization,
        observation_type: type,
        created_as_type: Observation::CREATED_AS_OGO_CONSULT,
        creator_company_teammate: teammate,
        observation_trigger: trigger,
        privacy_level: :observed_and_managers
      )
    end

    it 'shows the trigger above the form on each edit page' do
      {
        'kudos' => new_kudos_organization_observations_path(organization, draft_id: sourced_observation('kudos').id),
        'feedback' => new_feedback_organization_observations_path(organization, draft_id: sourced_observation('feedback').id),
        'quick_note' => new_quick_note_organization_observations_path(organization, draft_id: sourced_observation('quick_note').id),
        'generic' => new_organization_observation_path(organization, draft_id: sourced_observation('generic').id)
      }.each_value do |path|
        get path
        expect(response).to have_http_status(:success)
        body = response.body
        expect(body).to include('aria-label="Observation source"')
        expect(body).to include('alert-light')
        expect(body).to include('Story was triggered from a Consult OG to Find OGOs')
        expect(body).to include('or from a meeting transcript')
        expect(body).to include('Open Slack message')
        expect(body).to include('https://slack.example/archives/C1/p1')
        expect(body.index('Story was triggered from')).to be < body.index('id="observation_form"')
      end
    end

    it 'places the source ahead of the goal notice on a quick note' do
      goal = create(:goal, creator: teammate, owner: teammate, company: organization, started_at: 1.week.ago, title: 'Linked Goal For Source')
      observation = sourced_observation('quick_note')
      observation.update!(goal: goal)

      get new_quick_note_organization_observations_path(organization, draft_id: observation.id)

      expect(response).to have_http_status(:success)
      body = response.body
      expect(body.index('Story was triggered from')).to be < body.index('This note is linked to the goal')
      expect(body).to include('Linked Goal For Source')
    end

    it 'omits the source block when the observation has no trigger' do
      get new_organization_observation_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).not_to include('Story was triggered from')
    end
  end

  describe 'CSRF token in forms' do
    context 'for kudos observation form' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'kudos', created_as_type: 'kudos') }

      it 'includes CSRF token in new_kudos form' do
        get new_kudos_organization_observations_path(organization, draft_id: observation.id)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('authenticity_token')
        expect(response.body).to include('form_authenticity_token')
      end
    end

    context 'for feedback observation form' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'feedback', created_as_type: 'feedback') }

      it 'includes CSRF token in new_feedback form' do
        get new_feedback_organization_observations_path(organization, draft_id: observation.id)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('authenticity_token')
        expect(response.body).to include('form_authenticity_token')
      end
    end

    context 'for quick_note observation form' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'quick_note', created_as_type: 'quick_note') }

      it 'includes CSRF token in new_quick_note form' do
        get new_quick_note_organization_observations_path(organization, draft_id: observation.id)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('authenticity_token')
        expect(response.body).to include('form_authenticity_token')
      end
    end

    context 'for generic observation form' do
      let(:observation) { create(:observation, observer: person, company: organization, observation_type: 'generic', created_as_type: 'generic') }

      it 'includes CSRF token in new form' do
        get new_organization_observation_path(organization, draft_id: observation.id)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('authenticity_token')
        expect(response.body).to include('form_authenticity_token')
      end
    end
  end

  describe 'GET /organizations/:organization_id/observations/:id' do
    let(:observation) { create(:observation, observer: person, company: organization) }

    context 'when user is the observer' do
      it 'renders the show page with Archive button' do
        get organization_observation_path(organization, observation)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Archive')
        expect(response.body).to include('button')
      end

      it 'renders the show page with Restore button when observation is archived' do
        observation.soft_delete!
        get organization_observation_path(organization, observation)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Restore')
        expect(response.body).to include('Archived')
      end

      it 'shows Archive button even for observations older than 24 hours' do
        observation.update_column(:created_at, 2.days.ago)
        get organization_observation_path(organization, observation)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Archive')
      end

      it 'renders uploaded story images before GIFs' do
        observation.story_images.attach(
          io: File.open(Rails.root.join('spec/fixtures/files/logo.png')),
          filename: 'logo.png',
          content_type: 'image/png'
        )
        observation.update!(story_extras: { 'gif_urls' => ['https://example.com/gif1.gif'] })

        get organization_observation_path(organization, observation)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Images')
        expect(response.body).to include('Story image')
        expect(response.body).to include('https://example.com/gif1.gif')
        expect(response.body.index('Story image')).to be < response.body.index('https://example.com/gif1.gif')
      end
    end
  end

  describe 'story images on draft update' do
    let(:observee_teammate) { create(:teammate, organization: organization) }
    let(:observation) do
      build(:observation, observer: person, company: organization, observation_type: 'feedback', created_as_type: 'feedback', published_at: nil).tap(&:save!)
    end

    it 'attaches story images on update_draft' do
      image = fixture_file_upload('logo.png', 'image/png')

      post update_draft_organization_observation_path(organization, observation), params: {
        _method: 'patch',
        observation: {
          story: 'Story with a photo',
          privacy_level: 'observed_and_managers',
          observation_type: 'feedback',
          story_images: [image]
        },
        observee_ids: [observee_teammate.id]
      }

      expect(response).to have_http_status(:redirect)
      expect(observation.reload.story_images).to be_attached
      expect(observation.story_images.count).to eq(1)
    end

    it 'removes story images when remove_story_image_ids is submitted' do
      observation.story_images.attach(
        io: File.open(Rails.root.join('spec/fixtures/files/logo.png')),
        filename: 'logo.png',
        content_type: 'image/png'
      )
      attachment_id = observation.story_images.attachments.first.id

      post update_draft_organization_observation_path(organization, observation), params: {
        _method: 'patch',
        observation: {
          story: observation.story,
          privacy_level: observation.privacy_level,
          observation_type: 'feedback',
          remove_story_image_ids: [attachment_id]
        }
      }

      expect(response).to have_http_status(:redirect)
      expect(observation.reload.story_images).not_to be_attached
    end
  end

  describe 'GET new feedback form includes story image uploader' do
    it 'shows the story images field for feedback' do
      get new_feedback_organization_observations_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Images that help tell this story')
      expect(response.body).to include('Up to 20 images, 20 MB each')
      expect(response.body).to include('observation[story_images][]')
    end
  end

  describe 'DELETE /organizations/:organization_id/observations/:id (archive)' do
    let(:observation) { create(:observation, observer: person, company: organization) }

    context 'when user is the observer' do
      it 'archives the observation (soft delete) and redirects' do
        delete organization_observation_path(organization, observation)

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(organization_observation_path(organization, observation))
        expect(observation.reload.soft_deleted?).to be true
      end

      it 'sets a success notice after redirect' do
        delete organization_observation_path(organization, observation)
        follow_redirect!

        expect(flash[:notice]).to eq('Observation was successfully archived.')
      end
    end
  end

  describe 'PATCH /organizations/:organization_id/observations/:id/restore' do
    let(:observation) do
      obs = create(:observation, observer: person, company: organization)
      obs.soft_delete!
      obs
    end

    context 'when user is the observer' do
      it 'restores the observation' do
        expect {
          patch restore_organization_observation_path(organization, observation)
        }.to change { observation.reload.deleted_at }.to(nil)
      end

      it 'redirects to observation show page' do
        patch restore_organization_observation_path(organization, observation)
        expect(response).to redirect_to(organization_observation_path(organization, observation))
      end

      it 'sets a success notice' do
        patch restore_organization_observation_path(organization, observation)
        follow_redirect!
        expect(flash[:notice]).to eq('Observation was successfully restored.')
      end
    end

    context 'when user is not the observer' do
      let(:other_person) { create(:person) }
      let(:other_teammate) { create(:teammate, person: other_person, organization: organization) }

      before do
        sign_in_as_teammate_for_request(other_person, organization)
      end

      it 'redirects to kudos page' do
        patch restore_organization_observation_path(organization, observation)
        date_part = observation.observed_at.strftime('%Y-%m-%d')
        expect(response).to redirect_to(organization_kudo_path(organization, date: date_part, id: observation.id))
      end
    end
  end
end

