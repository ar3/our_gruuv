require 'rails_helper'

RSpec.describe 'Organizations::Search', type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: organization, can_manage_maap: true) }

  before do
    # Create active employment for the teammate
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    teammate.update!(first_employed_at: 1.year.ago)
  end

  describe 'GET /organizations/:organization_id/search' do
    context 'when user is authenticated and authorized' do
      before do
        sign_in_as_teammate_for_request(person, organization)
      end

      context 'without search query' do
        it 'returns success' do
          get organization_search_path(organization)
          expect(response).to have_http_status(:success)
        end

        it 'hides the header search and keeps the page search field' do
          get organization_search_path(organization)
          expect(response.body).to include('header-search')
          expect(response.body).to include('d-none')
          expect(response.body).to include('search-page-query')
          expect(response.body).to include('Search Results')
          expect(response.body).to include('search-page-layout')
          expect(response.body).to include('search-page-ask')
          expect(response.body).to include('search-ask-widen')
          expect(response.body).to include('Widen Ask OG')
          expect(response.body).to include('search-page#toggleAskWidth')
          expect(response.body).to include('search-page-results')
          expect(response.body).to include('Type in the search box as if you are talking to OG, then choose Ask OG to start the conversation.')
          expect(response.body).to include('Search')
          expect(response.body).to include('disabled')
          expect(response.body).not_to include('is-conversation')
        end

        it 'displays all searchable resource types on the page' do
          get organization_search_path(organization)
          expect(response).to have_http_status(:success)

          body = response.body
          # Placeholder and/or "Start Searching" copy list all searchable resources
          expect(body).to include('people')
          expect(body).to include('organizations')
          expect(body).to include('teams')
          expect(body).to include('departments')
          expect(body).to include('observations')
          expect(body).to include('assignments')
          expect(body).to include('abilities')
          expect(body).to include('titles')
          expect(body).to include('positions')
          expect(body).to include('values')
          expect(body).to include('Clarity docs')
        end

        it 'assigns empty query' do
          get organization_search_path(organization)
          expect(assigns(:query)).to eq('')
        end

        it 'assigns empty results' do
          get organization_search_path(organization)
          expect(assigns(:results)).to be_present
          expect(assigns(:results)[:total_count]).to eq(0)
          expect(assigns(:results)[:people]).to be_empty
          expect(assigns(:results)[:organizations]).to be_empty
          expect(assigns(:results)[:observations]).to be_empty
          expect(assigns(:results)[:assignments]).to be_empty
          expect(assigns(:results)[:abilities]).to be_empty
          expect(assigns(:results)[:titles]).to be_empty
          expect(assigns(:results)[:aspirations]).to be_empty
          expect(assigns(:results)[:teams]).to be_empty
          expect(assigns(:results)[:departments]).to be_empty
          expect(assigns(:results)[:positions]).to be_empty
          expect(assigns(:results)[:documents]).to be_empty
          expect(assigns(:results)[:goals]).to be_empty
          expect(assigns(:results)[:seats]).to be_empty
          expect(assigns(:results)[:albums]).to be_empty
        end

        it 'shows recent search, visit, and Ask OG groups on the empty search page' do
          SearchQueryLog.record!(organization: organization, company_teammate: teammate, query: 'Ashley', results_count: 3)
          SearchQueryLog.record!(organization: organization, company_teammate: teammate, query: 'Ashley', results_count: 3)
          PageVisit.create!(person: person, url: organization_assignments_path(organization), page_title: 'Assignments', visited_at: 1.hour.ago, visit_count: 1)
          PageVisit.create!(person: person, url: organization_search_path(organization, q: 'Ashley'), page_title: 'Search', visited_at: Time.current, visit_count: 2)

          get organization_search_path(organization)
          expect(response).to have_http_status(:success)
          expect(response.body).to include('Recent searches')
          expect(response.body).to include('Recently visited')
          expect(response.body).to include('Recent Ask OG')
          expect(response.body).to include('Ashley')
          expect(response.body).to include('Assignments')
          expect(response.body).to include('Remove')
          expect(response.body).to include('Clear')
          expect(response.body).not_to include('page_title">Search')
          expect(assigns(:recent_pages).map(&:page_title)).not_to include('Search')
        end

        it 'renders the show template' do
          get organization_search_path(organization)
          expect(response).to render_template(:show)
        end

        it 'assigns the organization' do
          get organization_search_path(organization)
          expect(assigns(:organization).id).to eq(organization.id)
        end
      end

      context 'with search query' do
        it 'returns success' do
          get organization_search_path(organization, q: 'test')
          expect(response).to have_http_status(:success)
        end

        it 'assigns the query parameter' do
          get organization_search_path(organization, q: 'test query')
          expect(assigns(:query)).to eq('test query')
        end

        it 'strips whitespace from query' do
          get organization_search_path(organization, q: '  test query  ')
          expect(assigns(:query)).to eq('test query')
        end

        it 'assigns search results' do
          get organization_search_path(organization, q: 'test')
          expect(assigns(:results)).to be_present
          expect(assigns(:results)).to have_key(:people)
          expect(assigns(:results)).to have_key(:organizations)
          expect(assigns(:results)).to have_key(:observations)
          expect(assigns(:results)).to have_key(:assignments)
          expect(assigns(:results)).to have_key(:abilities)
          expect(assigns(:results)).to have_key(:titles)
          expect(assigns(:results)).to have_key(:aspirations)
          expect(assigns(:results)).to have_key(:teams)
          expect(assigns(:results)).to have_key(:departments)
          expect(assigns(:results)).to have_key(:positions)
          expect(assigns(:results)).to have_key(:documents)
          expect(assigns(:results)).to have_key(:total_count)
        end

        it 'renders the show template' do
          get organization_search_path(organization, q: 'test')
          expect(response).to render_template(:show)
        end

        it 'assigns the organization' do
          get organization_search_path(organization, q: 'test')
          expect(assigns(:organization).id).to eq(organization.id)
        end
      end

      context 'with empty query parameter' do
        it 'treats empty string as no query' do
          get organization_search_path(organization, q: '')
          expect(assigns(:query)).to eq('')
          expect(assigns(:results)[:total_count]).to eq(0)
        end
      end

      context 'with Clarity documents in search results' do
        let!(:album) { create(:clarity_album, organization: organization, name: 'Onboarding Album') }
        let!(:linked_assignment) { create(:assignment, company: organization, title: 'Onboarding Assignment') }
        let!(:visible_document) do
          create(
            :document,
            :with_text_block,
            organization: organization,
            owner: teammate,
            title: 'UniqueClarityQuokkaPlaybook',
            body: 'How we onboard a new teammate'
          )
        end
        let(:other_owner) { create(:teammate, :unassigned_employee, organization: organization) }
        let!(:restricted_document) do
          create(
            :document,
            :owner_only,
            :with_text_block,
            organization: organization,
            owner: other_owner,
            title: 'RestrictedQuokkaSecret',
            body: 'Hidden from this searcher'
          )
        end

        before do
          visible_document.clarity_album_documents.create!(clarity_album: album)
          visible_document.document_links.create!(linkable: linked_assignment)
          Document.rebuild_pg_search_documents
        end

        it 'renders visible Clarity docs and hides restricted titles' do
          get organization_search_path(organization, q: 'UniqueClarityQuokkaPlaybook')
          expect(response).to have_http_status(:success)
          expect(response.body).to include("#{organization.name} Library")
          expect(response.body).to include('UniqueClarityQuokkaPlaybook')
          expect(response.body).to include(organization_clarity_document_path(organization, visible_document))
          expect(response.body).to include('Linked')
          expect(response.body).to include('Onboarding Assignment')
          expect(response.body).to include(organization_assignment_path(organization, linked_assignment))
          expect(response.body).to include('Onboarding Album')
          expect(response.body).to include(organization_clarity_album_path(organization, album))
          expect(response.body).not_to include('RestrictedQuokkaSecret')
          expect(assigns(:results)[:documents]).to include(visible_document)
          expect(assigns(:results)[:documents]).not_to include(restricted_document)
        end
      end

      context 'with people in search results' do
        let(:searchable_person) { create(:person, first_name: 'John', last_name: 'Doe', email: 'john.doe@example.com') }
        let(:searchable_teammate) { create(:company_teammate, person: searchable_person, organization: organization) }

        before do
          # Create active employment for the searchable person
          create(:employment_tenure, teammate: searchable_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
          searchable_teammate.update!(first_employed_at: 1.year.ago)
          
          # Index the person for search
          PgSearch::Multisearch.rebuild(Person)
        end

        it 'renders people results with correct links' do
          get organization_search_path(organization, q: 'John')
          expect(response).to have_http_status(:success)
          expect(response.body).to include('John')
          expect(response.body).to include('Doe')
          expect(response.body).to include('search-hit-mark')
          expect(response.body).to include('john.doe@example.com')
          # Should link to internal teammate view
          expect(response.body).to include(internal_organization_company_teammate_path(organization, searchable_teammate))
          # Should not have the error about undefined method
          expect(response.body).not_to include('teammate_organization_company_teammate_path')
        end

        it 'finds CompanyTeammate for people in results' do
          get organization_search_path(organization, q: 'John')
          expect(assigns(:results)[:people]).to include(searchable_person)
          # Verify the person has a teammate in the organization
          found_teammate = searchable_person.teammates.find_by(organization: organization)
          expect(found_teammate.id).to eq(searchable_teammate.id)
          expect(found_teammate).to be_a(CompanyTeammate)
        end
      end

      context 'with abilities in search results' do
        let(:department) { create(:department, company: organization, name: 'Engineering') }
        let(:searchable_ability) do
          create(
            :ability,
            company: organization,
            department: department,
            name: 'UniqueSearchableAbility',
            description: 'Description for search'
          )
        end

        before do
          search_results = {
            people: [],
            organizations: [],
            observations: [],
            assignments: [],
            abilities: [searchable_ability],
            titles: [],
            aspirations: [],
            teams: [],
            departments: [],
            positions: [],
            go_to: [],
            total_count: 1
          }
          query_double = instance_double(GlobalSearchQuery, call: search_results)
          allow(GlobalSearchQuery).to receive(:new).and_return(query_double)
        end

        it 'renders abilities results with department link' do
          get organization_search_path(organization, q: 'anything')
          expect(response).to have_http_status(:success)
          expect(assigns(:results)[:abilities]).to eq([searchable_ability])
          expect(response.body).to include('UniqueSearchableAbility')
          expect(response.body).to include('Engineering')
          expect(response.body).to include(organization_department_path(organization, department))
          expect(response.body).to include(organization_ability_path(organization, searchable_ability))
        end

        it 'renders no department when ability has none' do
          searchable_ability.update!(department: nil)
          get organization_search_path(organization, q: 'anything')
          expect(response).to have_http_status(:success)
          expect(response.body).to include('No department')
        end
      end

      context 'with values (aspirations) in search results' do
        let(:department) { create(:department, company: organization, name: 'Culture') }
        let(:searchable_aspiration) do
          create(
            :aspiration,
            company: organization,
            department: department,
            name: 'UniqueSearchableValue',
            description: 'Description for value search'
          )
        end

        before do
          search_results = {
            people: [],
            organizations: [],
            observations: [],
            assignments: [],
            abilities: [],
            titles: [],
            aspirations: [searchable_aspiration],
            teams: [],
            departments: [],
            positions: [],
            go_to: [],
            total_count: 1
          }
          query_double = instance_double(GlobalSearchQuery, call: search_results)
          allow(GlobalSearchQuery).to receive(:new).and_return(query_double)
        end

        it 'renders values results with department link' do
          get organization_search_path(organization, q: 'anything')
          expect(response).to have_http_status(:success)
          expect(assigns(:results)[:aspirations]).to eq([searchable_aspiration])
          expect(response.body).to include('Values')
          expect(response.body).to include('UniqueSearchableValue')
          expect(response.body).to include('Culture')
          expect(response.body).to include(organization_department_path(organization, department))
          expect(response.body).to include(organization_aspiration_path(organization, searchable_aspiration))
        end
      end

      context 'with teams in search results' do
        let(:department) { create(:department, company: organization, name: 'Platform') }
        let(:searchable_team) { create(:team, name: 'UniqueSearchableTeam', company: organization, department: department) }

        before do
          search_results = {
            people: [],
            organizations: [],
            observations: [],
            assignments: [],
            abilities: [],
            titles: [],
            aspirations: [],
            teams: [searchable_team],
            departments: [],
            positions: [],
            go_to: [],
            total_count: 1
          }
          query_double = instance_double(GlobalSearchQuery, call: search_results)
          allow(GlobalSearchQuery).to receive(:new).and_return(query_double)
        end

        it 'renders teams results with department link' do
          get organization_search_path(organization, q: 'anything')
          expect(response).to have_http_status(:success)
          expect(assigns(:results)[:teams]).to eq([searchable_team])
          expect(response.body).to include('Teams')
          expect(response.body).to include('UniqueSearchableTeam')
          expect(response.body).to include('Platform')
          expect(response.body).to include(organization_team_path(organization, searchable_team))
          expect(response.body).to include(organization_department_path(organization, department))
        end
      end

      context 'with departments in search results' do
        let(:searchable_department) { create(:department, company: organization, name: 'UniqueSearchableDepartment') }

        before do
          search_results = {
            people: [],
            organizations: [],
            observations: [],
            assignments: [],
            abilities: [],
            titles: [],
            aspirations: [],
            teams: [],
            departments: [searchable_department],
            positions: [],
            go_to: [],
            total_count: 1
          }
          query_double = instance_double(GlobalSearchQuery, call: search_results)
          allow(GlobalSearchQuery).to receive(:new).and_return(query_double)
        end

        it 'renders departments results' do
          get organization_search_path(organization, q: 'anything')
          expect(response).to have_http_status(:success)
          expect(assigns(:results)[:departments]).to eq([searchable_department])
          expect(response.body).to include('Departments')
          expect(response.body).to include('UniqueSearchableDepartment')
          expect(response.body).to include(organization_department_path(organization, searchable_department))
        end
      end

      context 'with positions in search results' do
        let(:major_level) { create(:position_major_level) }
        let(:title) { create(:title, :with_department, company: organization, external_title: 'UniqueSearchablePosition', position_major_level: major_level, department_name: 'Delivery') }
        let(:position_level) { create(:position_level, position_major_level: major_level, level: '2.1') }
        let(:searchable_position) { create(:position, title: title, position_level: position_level) }

        before do
          search_results = {
            people: [],
            organizations: [],
            observations: [],
            assignments: [],
            abilities: [],
            titles: [],
            aspirations: [],
            teams: [],
            departments: [],
            positions: [searchable_position],
            go_to: [],
            total_count: 1
          }
          query_double = instance_double(GlobalSearchQuery, call: search_results)
          allow(GlobalSearchQuery).to receive(:new).and_return(query_double)
        end

        it 'renders positions results with department link' do
          get organization_search_path(organization, q: 'anything')
          expect(response).to have_http_status(:success)
          expect(assigns(:results)[:positions]).to eq([searchable_position])
          expect(response.body).to include('Positions')
          expect(response.body).to include(searchable_position.display_name)
          expect(response.body).to include('Delivery')
          expect(response.body).to include(organization_position_path(organization, searchable_position))
          expect(response.body).to include(organization_department_path(organization, title.department))
        end
      end

      it 'shows the header search box on other pages' do
        get organization_observations_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Search and/or')
        expect(response.body).to include('Ask OG')
        expect(response.body).to include('header-search-placeholder')
        expect(response.body).to include('bi-search')
        expect(response.body).to include('bi-stars')
        expect(response.body).to include('header-search-input')
        expect(response.body).to include('header-create').or include('header-actions')
      end

      it 'returns top hits for the header dropdown' do
        create(:ability, company: organization, name: 'HeaderHitAbility', created_by: person, updated_by: person)
        Ability.rebuild_pg_search_documents if Ability.respond_to?(:rebuild_pg_search_documents)
        PgSearch::Multisearch.rebuild(Ability)

        get suggestions_organization_search_path(organization, q: 'HeaderHitAbility')
        expect(response).to have_http_status(:success)
        body = JSON.parse(response.body)
        expect(body['hits'].size).to be <= 3
        expect(body['hits'].map { |hit| hit['title'] }).to include('HeaderHitAbility')
        expect(body['hits'].first).to include('type', 'url', 'title')
        expect(body['ask_og_url']).to include('ask_og=1')
        expect(body['search_url']).to include('q=HeaderHitAbility')
      end

      it 'returns no header hits for a short query' do
        get suggestions_organization_search_path(organization, q: 'ab')
        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)['hits']).to eq([])
      end

      it 'returns header recents for an empty search' do
        SearchQueryLog.record!(organization: organization, company_teammate: teammate, query: 'core', results_count: 2)
        PageVisit.create!(person: person, url: organization_teams_path(organization), page_title: 'Teams', visited_at: 2.hours.ago, visit_count: 1)

        get recents_organization_search_path(organization)
        expect(response).to have_http_status(:success)
        body = JSON.parse(response.body)
        expect(body['recent_searches'].map { |row| row['query'] }).to include('core')
        expect(body['recent_pages'].map { |row| row['title'] }).to include('Teams')
        expect(body).to have_key('recent_ask_ogs')
      end

      it 'removes and clears recent searches' do
        SearchQueryLog.record!(organization: organization, company_teammate: teammate, query: 'remove-me', results_count: 1)
        SearchQueryLog.record!(organization: organization, company_teammate: teammate, query: 'keep-me', results_count: 1)

        delete recent_search_organization_search_path(organization, query: 'remove-me')
        expect(response).to redirect_to(organization_search_path(organization))
        expect(SearchQueryLog.where(company_teammate_id: teammate.id, query: 'remove-me')).to be_empty
        expect(SearchQueryLog.where(company_teammate_id: teammate.id, query: 'keep-me')).to exist

        delete recent_searches_organization_search_path(organization)
        expect(response).to redirect_to(organization_search_path(organization))
        expect(SearchQueryLog.where(company_teammate_id: teammate.id, organization_id: organization.id)).to be_empty
      end

      it 'finds a goal, seat, and album and highlights the matched title' do
        goal = create(:goal, :active, :everyone_in_company, creator: teammate, owner: teammate, title: 'UniqueGoalPageTitle')
        title = create(:title, company: organization, external_title: 'UniqueSeatPageTitle')
        seat = create(:seat, :open, title: title)
        album = create(:clarity_album, organization: organization, name: 'UniqueAlbumPageName')

        get organization_search_path(organization, q: 'UniqueGoalPageTitle')
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Goals')
        expect(response.body).to include(organization_goal_path(organization, goal))
        expect(response.body).to include('search-hit-mark')
        expect(response.body).to include(goal.search_status_label)

        get organization_search_path(organization, q: 'UniqueSeatPageTitle')
        expect(response.body).to include('Seats')
        expect(response.body).to include(organization_seat_path(organization, seat))

        get organization_search_path(organization, q: 'UniqueAlbumPageName')
        expect(response.body).to include('Clarity albums')
        expect(response.body).to include(organization_clarity_album_path(organization, album))
      end

      it 'ranks a closer name match ahead of a weaker body match in header hits' do
        create(:ability, company: organization, name: 'RankedAbilityExact', description: 'plain', created_by: person, updated_by: person)
        create(:assignment, company: organization, title: 'Other Assignment', tagline: 'RankedAbilityExact appears in the tagline')
        PgSearch::Multisearch.rebuild(Ability)
        PgSearch::Multisearch.rebuild(Assignment)

        get suggestions_organization_search_path(organization, q: 'RankedAbilityExact')
        hits = JSON.parse(response.body)['hits']
        expect(hits.first['title']).to eq('RankedAbilityExact')
        expect(hits.first['type']).to eq('Ability')
        expect(hits.first['title_html']).to include('search-hit-mark')
      end

      it 'finds a person from a partial name' do
        searchable_person = create(:person, first_name: 'Ashley', last_name: 'Headerprefix', email: 'ashley.header@example.com')
        searchable_teammate = create(:company_teammate, person: searchable_person, organization: organization)
        create(:employment_tenure, teammate: searchable_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
        searchable_teammate.update!(first_employed_at: 1.year.ago)
        PgSearch::Multisearch.rebuild(Person)

        get suggestions_organization_search_path(organization, q: 'Ash')
        titles = JSON.parse(response.body)['hits'].map { |hit| hit['title'] }
        expect(titles.join(' ')).to include('Ashley')
      end

      it 'starts the no-results offer on the search page' do
        get organization_search_path(organization, q: 'zzznomatchxyz123')
        expect(response).to have_http_status(:success)
        expect(response.body).to include('ask-og-loader')
        expect(response.body).to include('offer=1')
        expect(response.body).to include('is-conversation')
        expect(response.body).to include('search-page-ask')
      end

      it 'returns live results without recording the search' do
        expect {
          get results_organization_search_path(organization, q: 'live query')
        }.not_to change(SearchQueryLog, :count)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('No Results Found').or include('results')
        expect(response.body).not_to include('ask-og-loader')
      end

      it 'returns a matching live result without recording the search' do
        create(:ability, company: organization, name: 'LiveResultAbility', created_by: person, updated_by: person)
        PgSearch::Multisearch.rebuild(Ability)

        expect {
          get results_organization_search_path(organization, q: 'LiveResultAbility')
        }.not_to change(SearchQueryLog, :count)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('LiveResultAbility')
        expect(response.body).to include('Abilities')
      end

      it 'keeps an explicit Ask OG conversation beside the results' do
        get organization_search_path(organization, q: 'logged query', ask_og: 1)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('is-conversation')
        expect(response.body).to include('search-page-ask')
        expect(response.body).to include('search-page-layout')
        expect(response.body).to include('ask-og-loader')
        expect(response.body).to include('ask_ogs/panel')
      end

      it 'opens a recent Ask OG thread beside the results' do
        started = Assistant::StartAskOg.call(
          organization: organization,
          company_teammate: teammate,
          query: 'prior ask thread'
        )
        consultation = started.value[:consultation]
        consultation.update!(status: 'completed', completed_at: Time.current, units_completed: 1)

        get organization_search_path(organization, ask_og_id: consultation.id)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('is-conversation')
        expect(response.body).to include('search-page-ask')
        expect(response.body).to include('ask-og-loader')
        expect(response.body).to include(consultation.id.to_s)
      end
    end

    context 'when user is unauthenticated' do
      it 'redirects to login' do
        get organization_search_path(organization)
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(login_path)
      end
    end

    context 'when user is authenticated but not a teammate' do
      let(:other_person) { create(:person) }
      let(:other_organization) { create(:organization) }
      let(:other_teammate) { create(:teammate, person: other_person, organization: other_organization) }

      before do
        create(:employment_tenure, teammate: other_teammate, company: other_organization, started_at: 1.year.ago, ended_at: nil)
        other_teammate.update!(first_employed_at: 1.year.ago)
        sign_in_as_teammate_for_request(other_person, other_organization)
      end

      it 'redirects with authorization error' do
        get organization_search_path(organization)
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(dashboard_organization_path(other_organization))
      end
    end
  end
end

