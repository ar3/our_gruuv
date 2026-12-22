require 'rails_helper'

RSpec.describe 'Organizations::Seats', type: :request do
  let(:person) { create(:person) }
  let(:company) { create(:organization) }
  let(:person_teammate) { create(:teammate, person: person, organization: company, first_employed_at: 1.year.ago, can_manage_maap: true) }
  let(:position_major_level) { create(:position_major_level, major_level: 1, set_name: 'Engineering') }
  let(:title) { create(:title, company: company, position_major_level: position_major_level) }
  let(:position_level) { create(:position_level, position_major_level: position_major_level, level: '1.1') }
  let(:position) { create(:position, title: title, position_level: position_level) }
  let(:seat) { create(:seat, title: title, seat_needed_by: Date.current) }

  before do
    # Ensure teammate has MAAP access
    person_teammate.update!(can_manage_maap: true)
    # Reload as CompanyTeammate to ensure methods are available
    person_ct = CompanyTeammate.find(person_teammate.id)
    
    # Mock authentication
    allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(person)
    allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(person_ct)
    allow_any_instance_of(ApplicationController).to receive(:current_organization).and_return(company)
    # Set session for controller
    allow_any_instance_of(ApplicationController).to receive(:session).and_return({ current_company_teammate_id: person_teammate.id })
  end

  describe 'GET /organizations/:organization_id/seats (index)' do
    it 'shows Other Seat tools with Proposed Seats and no View Suggested in the create menu' do
      get organization_seats_path(company)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Other Seat tools:')
      expect(response.body).to include('Proposed Seats')
      expect(response.body).to include(organization_maap_seat_creates_path(company))
      expect(response.body).to include('Suggest MAAP changes')
      expect(response.body).not_to include('View Suggested New Seats')
    end
  end

  describe 'GET /organizations/:organization_id/seats/:id' do
    before { position }

    it 'places linked Clarity docs after seat details and before other info' do
      document_owner = CompanyTeammate.find(person_teammate.id)
      document = create(:document, :with_text_block, organization: company, owner: document_owner, title: "Seat Hiring Notes")
      document.document_links.create!(linkable: seat)

      get organization_seat_path(company, seat)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("seatShowPageHelp")
      expect(response.body).to include("Clarity docs linked to #{seat.display_name}")
      expect(response.body).to include("Seat Hiring Notes")
      expect(response.body).to include("Add Document")
      expect(response.body).to include(choose_clarity_document_organization_seat_path(company, seat))
    end

    it 'renders the seat and Required Abilities from the earliest title position' do
      ability = create(
        :ability,
        company: company,
        created_by: person,
        updated_by: person,
        name: 'Widget Craft',
        description: 'Skill for making widgets.',
        milestone_2_description: 'Builds widgets alone.'
      )
      assignment = create(:assignment, company: company, title: 'Build Widget')
      create(:position_assignment, :required, position: position, assignment: assignment)
      create(:assignment_ability, assignment: assignment, ability: ability, milestone_level: 2)
      create(:position_ability, position: position, ability: ability, milestone_level: 2)

      title.update!(position_summary: 'Title-level summary for the seat JD.')
      position.update!(position_summary: 'Position-level summary for the seat JD.')

      get organization_seat_path(company, seat)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(seat.display_name)
      expect(response.body).to include('Job Description')
      expect(response.body).to include('Summary:')
      expect(response.body).to include('Title-level summary for the seat JD.')
      expect(response.body).to include('Position-level summary for the seat JD.')
      expect(response.body).to include('Required Abilities (skills, knowledge, and behaviors)')
      expect(response.body).to include('Widget Craft')
      expect(response.body).to include('Skill for making widgets.')
      expect(response.body).to include('Milestone 2 (Advanced)')
      expect(response.body).to include('Assignments that require at least this milestone:')
      expect(response.body).to include('Build Widget')
      expect(response.body).to include('Also required directly by the position.')
      expect(response.body).to include('Additional Abilities required')
      expect(response.body).to include('Current source for Job Description HR fields')
      expect(response.body).to include('Click to Configure Seat')
      expect(response.body).to include(edit_organization_seat_path(company, seat))
    end

    it 'links Title and Position when no combined summary is available' do
      title.update!(position_summary: nil)
      position.update!(position_summary: nil)

      get organization_seat_path(company, seat)

      expect(response).to have_http_status(:success)
      expect(response.body).to match(%r{No summary provided on the <a[^>]*>Title</a> or the specific <a[^>]*>Position</a>})
      expect(response.body).to include(organization_title_path(company, title))
      expect(response.body).to include(organization_position_path(company, position))
    end

    it 'renders other info section with related seats, org chart tabs, and who has filled this seat' do
      peer = create(:seat, title: title, seat_needed_by: Date.current + 1.month)
      past_person = create(:person, first_name: 'Jordan', last_name: 'Lee')
      past_teammate = create(:teammate, :assigned_employee, person: past_person, organization: company)
      create(:employment_tenure, :with_seat, company: company, company_teammate: past_teammate, seat: seat, started_at: 1.year.ago, ended_at: 1.month.ago)

      get organization_seat_path(company, seat)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Other info about this seat')
      expect(response.body).to include('Seats with the same primary title')
      expect(response.body).to include(peer.display_name)
      expect(response.body).to include('Reporting org chart')
      expect(response.body).to include('Highcharts org')
      expect(response.body).to include('Highcharts boxes')
      expect(response.body).to include('treemap.js')
      expect(response.body).to include('treegraph.js')
      expect(response.body).to include('Cytoscape')
      expect(response.body).to include('data-controller="seat-org-chart"')
      expect(response.body).to include('Who has filled this seat')
      expect(response.body).to include(past_person.display_name)
      expect(response.body).to include(organization_teammate_position_path(company, past_teammate))
    end

    it 'uses the standard show layout with seat switcher, edit, actions, and page help' do
      get organization_seat_path(company, seat)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Switch seat')
      expect(response.body).to include('Edit Seat')
      expect(response.body).to include('seatShowPageHelp')
      expect(response.body).to include('Actions')
      expect(response.body).to include('Seat Defense')
      expect(response.body).to include(edit_organization_seat_path(company, seat))
      expect(response.body).to include(archive_organization_seat_path(company, seat))
      expect(response.body).to match(/>\s*Edit\s*</)
      expect(response.body).to include('Archive')
    end

    it 'links title, department, and team in the intro' do
      department = create(:department, company: company, name: 'Engineering')
      team = create(:team, company: company, department: department, name: 'Platform')
      title.update!(department: department)
      seat.update!(team: team)

      get organization_seat_path(company, seat)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization_title_path(company, title))
      expect(response.body).to include(organization_department_path(company, department))
      expect(response.body).to include(organization_team_path(company, team))
    end
  end

  describe 'GET /organizations/:organization_id/seats/:id/edit' do
    it 'opt-groups title, team, and reports-to by department' do
      department = create(:department, company: company, name: 'Engineering')
      title.update!(department: department)
      team = create(:team, company: company, department: department, name: 'Platform')
      peer = create(:seat, :open, title: title, seat_needed_by: Date.current + 2.months)
      seat.update!(team: team)

      get edit_organization_seat_path(company, seat)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('optgroup label="Engineering"')
      expect(response.body).to include(title.external_title)
      expect(response.body).to include('same department as the title')
      expect(response.body).to include(team.name)
      expect(response.body).to include("Open / unfilled · #{peer.display_name}")
      expect(response.body).to include("Status")
      expect(response.body).to include("Draft")
      expect(response.body).to include("Being Considered")
      expect(response.body).not_to include('value="archived"')
      expect(response.body).to include('Archive / Restore on the seat page')
    end

    it 'redirects when the seat is archived' do
      seat.archive!

      get edit_organization_seat_path(company, seat)

      expect(response).to redirect_to(organization_seat_path(company, seat))
      expect(flash[:alert]).to include('Restore this seat to Draft before editing')
    end
  end

  describe 'GET /organizations/:organization_id/seats' do
    let(:department) { create(:department, company: company, name: 'Engineering') }
    let(:indexed_title) { create(:title, company: company, department: department, position_major_level: position_major_level) }
    let!(:indexed_seat) { create(:seat, :open, title: indexed_title, seat_needed_by: Date.current) }

    it 'renders View Title and View this seat links without row edit or delete' do
      get organization_seats_path(company)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('View Title')
      expect(response.body).to include('View this seat')
      expect(response.body).to include('>Title</th>')
      expect(response.body).not_to include('>Position Type</th>')
      expect(response.body).to include('Filled only')
      expect(response.body).to include('Unfilled only')
      expect(response.body).to include('All Open')
      expect(response.body).to include('Draft only')
      expect(response.body).to include(organization_title_path(company, indexed_title))
      expect(response.body).to include(organization_seat_path(company, indexed_seat))
      expect(response.body).not_to include(edit_organization_seat_path(company, indexed_seat))
    end

    it 'shows the standard spotlight footer with status and has-direct-reports chips' do
      get organization_seats_path(company)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Switch object')
      expect(response.body).to include('Switch page type')
      expect(response.body).to include(organization_seats_health_path(company))
      expect(response.body).to include(organization_insights_seats_path(company))
      expect(response.body).to include('Modify Filters')
      expect(response.body).to include('btn-group-xs')
      expect(response.body).to include('spotlight-footer-quick-filter')
      expect(response.body).to include('Has direct reports')
      expect(response.body).to include('No direct reports')
      expect(response.body).to include('seat-sort-direction')
      expect(response.body).to include('Sort:')
      expect(response.body).to include('spotlight-footer-popover')
      expect(response.body).not_to include('Same status filter can be set in')
      expect(assigns(:current_spotlight)).to eq('coverage_overview')
      expect(assigns(:current_direction)).to be_present
    end

    it 'defaults to Table view and keeps Quick View available' do
      get organization_seats_path(company)

      expect(response).to have_http_status(:success)
      expect(assigns(:current_view)).to eq('table')
      expect(response.body).to include('Quick View')
      expect(response.body).not_to include('seats-quick-view-layout')
      expect(response.body).to include(indexed_title.external_title)
    end

    it 'renders nested department Quick View with title and seat selection' do
      parent = create(:department, company: company, name: 'Seat Parent')
      child = create(:department, company: company, name: 'Seat Child', parent_department: parent)
      nested_title = create(:title, company: company, department: child,
                                    position_major_level: position_major_level,
                                    external_title: 'Nested Quick Seat Title')
      nested_seat = create(:seat, :open, title: nested_title, seat_needed_by: Date.current,
                                         job_posting_url: 'https://example.com/jobs/quick-seat')
      create(:title, company: company, position_major_level: position_major_level,
                     external_title: 'Unfiled Quick Seat Title').tap do |unfiled_title|
        create(:seat, :open, title: unfiled_title, seat_needed_by: Date.current)
      end

      get organization_seats_path(company, view: 'quick_view')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('seats-quick-view-layout')
      expect(response.body).to include('quick-view-folder')
      expect(response.body).to include('Seat Parent')
      expect(response.body).to include('Seat Child')
      expect(response.body).to include('No Department')
      expect(response.body).to include('Nested Quick Seat Title')
      expect(response.body).to include(seats_quick_view_organization_title_path(company, nested_title))
      expect(response.body).to include(quick_view_organization_seat_path(company, nested_seat))
      expect(response.body).to include('Select a title or seat to preview it here.')
      expect(response.body).not_to include('https://example.com/jobs/quick-seat')

      get organization_seats_path(company, view: 'quick_view', qv_title: nested_title.id)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Nested Quick Seat Title')
      expect(response.body).to include('Major level')
      expect(response.body).to include(nested_seat.display_name)
      expect(response.body).to include('Open full page')
      expect(response.body).to include(organization_title_path(company, nested_title))
      expect(response.body).to include('is-selected')

      get organization_seats_path(company, view: 'quick_view', seat: nested_seat.id)
      expect(response).to have_http_status(:success)
      expect(response.body).to include(nested_seat.display_name)
      expect(response.body).to include('https://example.com/jobs/quick-seat')
      expect(response.body).to include('Open full page')
      expect(response.body).to include(organization_seat_path(company, nested_seat))
      expect(response.body).to include('is-selected')

      get quick_view_organization_seat_path(company, nested_seat),
          headers: { 'Turbo-Frame' => 'seats_quick_view' }
      expect(response).to have_http_status(:success)
      expect(response.body).to include('seats_quick_view')
      expect(response.body).to include(nested_seat.display_name)
      expect(response.body).to include('https://example.com/jobs/quick-seat')

      get quick_view_organization_seat_path(company, nested_seat)
      expect(response).to redirect_to(organization_seats_path(company, view: 'quick_view', seat: nested_seat.id))

      get seats_quick_view_organization_title_path(company, nested_title),
          headers: { 'Turbo-Frame' => 'seats_quick_view' }
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Nested Quick Seat Title')
      expect(response.body).to include('Open full page')

      get seats_quick_view_organization_title_path(company, nested_title)
      expect(response).to redirect_to(organization_seats_path(company, view: 'quick_view', qv_title: nested_title.id))
    end

    it 'keeps Quick View available from customize view' do
      get customize_view_organization_seats_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('view_quick_view')
      expect(response.body).to include('Quick View')

      patch update_view_organization_seats_path(company),
            params: { view: 'quick_view' }
      expect(response).to have_http_status(:redirect)
      expect(response.location).to include('view=quick_view')

      get organization_seats_path(company, view: 'quick_view')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('seats-quick-view-layout')
    end

    it 'keeps the spotlight footer when spotlight is none' do
      get organization_seats_path(company, spotlight: 'none')

      expect(response).to have_http_status(:success)
      expect(assigns(:current_spotlight)).to eq('none')
      expect(response.body).to include('Modify Filters')
      expect(response.body).to include('seat-sort-direction')
      expect(response.body).not_to include('Total Active Employees')
    end

    it 'filters by has_direct_reports from the footer chip' do
      get organization_seats_path(company, has_direct_reports: 'true')

      expect(response).to have_http_status(:success)
      expect(assigns(:current_has_direct_reports)).to eq('true')
      expect(assigns(:current_filters)[:has_direct_reports]).to eq('true')
    end

    it 'hides create-missing actions behind a muted expand link when gaps exist' do
      create(:title, company: company, position_major_level: position_major_level, external_title: 'Orphan Title')

      get organization_seats_path(company)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Create missing seats…')
      expect(response.body).to include('createMissingSeatsTools')
      expect(response.body).to include('Create missing title seats')
      expect(response.body).to include('btn-outline-primary')
      expect(response.body).not_to include('Create Missing Seats')
      expect(response.body).not_to match(/btn-primary[^>]*Create missing (employee|title) seats/i)
    end

    it 'links filled seat filler casual name to the internal teammate page' do
      filled_seat = create(:seat, :filled, title: indexed_title, seat_needed_by: Date.current + 1.month)
      filler_person = create(:person, first_name: 'Alex', preferred_name: 'Alex')
      filler_teammate = create(:teammate, :assigned_employee, person: filler_person, organization: company)
      create(:employment_tenure, :with_seat, company: company, company_teammate: filler_teammate, seat: filled_seat, ended_at: nil)

      get organization_seats_path(company, state: ['filled'])

      expect(response).to have_http_status(:success)
      expect(response.body).to include(internal_organization_company_teammate_path(company, filler_teammate))
      expect(response.body).to include('>Alex</a>')
    end
  end

  describe 'GET /organizations/:organization_id/seats/customize_view' do
    it 'returns http success' do
      get customize_view_organization_seats_path(company)
      expect(response).to have_http_status(:success)
    end

    it 'renders the customize view template' do
      get customize_view_organization_seats_path(company)
      expect(response).to render_template(:customize_view)
      expect(response).to render_template(layout: 'overlay')
    end

    it 'loads current filters and view state' do
      get customize_view_organization_seats_path(company, view: 'table_with_employee', state: ['open'])
      
      expect(response).to have_http_status(:success)
      # The view should render without syntax errors
      expect(response.body).to include('Customize Seats View')
      expect(response.body).to include('table_with_employee')
      expect(response.body).to include('open')
    end

    it 'sets return URL with current params' do
      get customize_view_organization_seats_path(company, view: 'table', state: ['filled'])
      
      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization_seats_path(company))
    end

    it 'displays all view style options' do
      get customize_view_organization_seats_path(company)
      
      expect(response.body).to include('Table')
      expect(response.body).to include('Table with Employee')
      expect(response.body).to include('MAAP Maturity/Health View')
    end

    it 'displays all filter options' do
      get customize_view_organization_seats_path(company)
      
      expect(response.body).to include('Draft')
      expect(response.body).to include('Being Considered')
      expect(response.body).to include('Open / unfilled')
      expect(response.body).to include('Open / filled')
      expect(response.body).to include('Closed')
      expect(response.body).to include('Archived')
      expect(response.body).to include('Has Direct Reports')
    end

    it 'displays preset options' do
      get customize_view_organization_seats_path(company)
      
      expect(response.body).to include('Seat hierarchy')
    end

    it 'displays sort field, direction, and No Spotlight' do
      get customize_view_organization_seats_path(company)

      expect(response.body).to include('id="sort_select"')
      expect(response.body).to include('id="direction_select"')
      expect(response.body).to include('No Spotlight')
      expect(response.body).to include('id="spotlight_none"')
      expect(response.body).to include('Coverage overview')
    end
  end

  describe 'PATCH /organizations/:organization_id/seats/update_view' do
    it 'redirects with view params' do
      patch update_view_organization_seats_path(company), params: {
        view: 'table_with_employee',
        state: ['open', 'filled']
      }
      
      expect(response).to have_http_status(:redirect)
      expect(response.location).to include(organization_seats_path(company).split('/').last)
      expect(response.location).to include('view=table_with_employee')
      expect(response.location).to include('state%5B%5D=open')
      expect(response.location).to include('state%5B%5D=filled')
    end

    it 'handles preset selection' do
      patch update_view_organization_seats_path(company), params: {
        preset: 'seat_hierarchy'
      }
      
      expect(response).to have_http_status(:redirect)
      expect(response.location).to include(organization_seats_path(company).split('/').last)
      expect(response.location).to include('view=seat_hierarchy')
    end

    it 'shows success notice' do
      patch update_view_organization_seats_path(company), params: {
        view: 'table'
      }
      
      expect(response).to have_http_status(:redirect)
      follow_redirect!
      expect(flash[:notice]).to eq('View updated successfully.')
    end
  end

  describe 'GET /organizations/:organization_id/seats/:id/manage_titles' do
    let!(:second_title) { create(:title, company: company, position_major_level: position_major_level, external_title: 'Staff Engineer') }

    it 'returns http success' do
      get manage_titles_organization_seat_path(company, seat)
      expect(response).to have_http_status(:success)
    end

    it 'renders the manage titles selection page' do
      get manage_titles_organization_seat_path(company, seat)

      expect(response.body).to include('Manage Titles')
      expect(response.body).to include('Select Titles')
      expect(response.body).to include(title.external_title)
      expect(response.body).to include(second_title.external_title)
    end

    it 'shows selection toolbar with search' do
      get manage_titles_organization_seat_path(company, seat)

      expect(response.body).to include('placeholder="Search titles..."')
      expect(response.body).to include('aria-label="Filter titles"')
      expect(response.body).to include('None selected')
      expect(response.body).to include('data-controller="selection-toolbar options-filter"')
    end

    it 'shows enabled save buttons at top and bottom when titles exist' do
      get manage_titles_organization_seat_path(company, seat)

      assert_select 'input[type="submit"][value="Save Titles"]', count: 2
    end

    it 'marks currently associated titles as checked' do
      seat.update!(title_ids: [title.id, second_title.id])

      get manage_titles_organization_seat_path(company, seat)

      checkbox_html = response.body[/<input[^>]*id=["']title_#{second_title.id}["'][^>]*>/]
      expect(checkbox_html).to be_present
      expect(checkbox_html).to include('checked')
    end

    it 'links manage titles from the seat show page' do
      get organization_seat_path(company, seat)

      expect(response.body).to include(manage_titles_organization_seat_path(company, seat))
      expect(response.body).to include('Manage titles')
    end

    context 'without MAAP permission' do
      before do
        person_teammate.update!(can_manage_maap: false)
        person_ct = CompanyTeammate.find(person_teammate.id)
        allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(person_ct)
      end

      it 'denies access' do
        get manage_titles_organization_seat_path(company, seat)
        expect(response).to redirect_to(root_path)
      end
    end
  end

  describe 'PATCH /organizations/:organization_id/seats/:id/update_titles' do
    let!(:second_title) { create(:title, company: company, position_major_level: position_major_level, external_title: 'Staff Engineer') }

    it 'updates associated titles and redirects to the seat' do
      patch update_titles_organization_seat_path(company, seat), params: {
        title_ids: [title.id, second_title.id]
      }

      expect(response).to redirect_to(organization_seat_path(company, seat))
      seat.reload
      expect(seat.associated_title_ids).to contain_exactly(title.id, second_title.id)
      expect(seat.title_id).to eq(title.id)
    end

    it 'rejects an empty selection' do
      patch update_titles_organization_seat_path(company, seat), params: {
        title_ids: []
      }

      expect(response).to redirect_to(manage_titles_organization_seat_path(company, seat))
      expect(flash[:alert]).to include('at least one title')
    end
  end

  describe 'GET /organizations/:organization_id/seats/:id/archive' do
    it 'shows archive confirmation and blocks when an active tenure exists' do
      filler = create(:teammate, :assigned_employee, organization: company)
      create(:employment_tenure, :with_seat, company: company, company_teammate: filler, seat: seat, ended_at: nil)

      get archive_organization_seat_path(company, seat)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Archive Seat')
      expect(response.body).to include('currently filling this seat')
      expect(response.body).to include(organization_teammate_position_path(company, filler))
      expect(response.body).not_to include('Archive seat</button>')
      expect(response.body).not_to include('value="Archive seat"')
    end

    it 'lists past tenures but does not allow archive after the seat was ever filled' do
      past_teammate = create(:teammate, :assigned_employee, organization: company)
      create(
        :employment_tenure,
        :with_seat,
        company: company,
        company_teammate: past_teammate,
        seat: seat,
        started_at: 1.year.ago,
        ended_at: 1.month.ago
      )

      get archive_organization_seat_path(company, seat)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('No active employment tenures')
      expect(response.body).to include('Past employment on this seat')
      expect(response.body).to include(organization_teammate_position_path(company, past_teammate))
      expect(response.body).not_to include('value="Archive seat"')
      expect(seat.reload).not_to be_archivable
    end

    it 'allows archive for a never-filled seat with no active tenures' do
      get archive_organization_seat_path(company, seat)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('No active employment tenures')
      expect(response.body).to include('value="Archive seat"')
    end
  end

  describe 'PATCH /organizations/:organization_id/seats/:id/restore' do
    it 'restores an archived seat to draft' do
      seat.archive!

      patch restore_organization_seat_path(company, seat)

      expect(response).to redirect_to(organization_seat_path(company, seat))
      expect(seat.reload.state).to eq('draft')
      expect(flash[:notice]).to include('restored to Draft')
    end
  end

  describe 'PATCH /organizations/:organization_id/seats/:id/execute_archive' do
    it 'archives when archivable' do
      patch execute_archive_organization_seat_path(company, seat)

      expect(response).to redirect_to(organization_seat_path(company, seat))
      expect(seat.reload).to be_archived
    end

    it 'refuses when an active tenure exists' do
      filler = create(:teammate, :assigned_employee, organization: company)
      create(:employment_tenure, :with_seat, company: company, company_teammate: filler, seat: seat, ended_at: nil)

      patch execute_archive_organization_seat_path(company, seat)

      expect(response).to redirect_to(archive_organization_seat_path(company, seat))
      expect(seat.reload).not_to be_archived
    end
  end

  describe 'seat show archive entry point' do
    it 'links to archive instead of hard delete' do
      get organization_seat_path(company, seat)

      expect(response.body).to include(archive_organization_seat_path(company, seat))
      expect(response.body).to include('Archive')
      expect(response.body).not_to include('Delete')
    end
  end
end

