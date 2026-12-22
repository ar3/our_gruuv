require 'rails_helper'

RSpec.describe 'Organizations::Assignments', type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:admin) { create(:person, :admin) }
  let(:manager) { create(:person) }
  let(:assignment) { create(:assignment, company: organization) }

  let(:person_teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }
  let(:admin_teammate) { create(:teammate, :unassigned_employee, person: admin, organization: organization) }
  let(:manager_teammate) { create(:teammate, :unassigned_employee, person: manager, organization: organization, can_manage_employment: true, can_manage_maap: true) }

  before do
    # Temporarily disable PaperTrail for request tests to avoid controller_info issues
    PaperTrail.enabled = false
  end

  after do
    # Re-enable PaperTrail after tests
    PaperTrail.enabled = true
  end

  describe 'GET /organizations/:organization_id/assignments' do
    context 'when user is a regular teammate' do
      before do
        person_teammate
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'allows access to index' do
        get organization_assignments_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Assignments')
      end

      it 'shows the standard spotlight footer with membership chips and sort direction' do
        get organization_assignments_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Modify Filters')
        expect(response.body).to include('btn-group-xs')
        expect(response.body).to include('spotlight-footer-quick-filter')
        expect(response.body).to include('All assignments')
        expect(response.body).to include('My current assignments')
        expect(response.body).to include('My possible assignments')
        expect(response.body).to include('assignment-sort-direction')
        expect(response.body).to include('Sort:')
        expect(response.body).to include('By Department')
        expect(response.body).to include('None')
        expect(response.body).to include('spotlight-footer-popover')
        expect(response.body).to include('Quick View')
        expect(response.body).to include('Table')
      end

      it 'renders Quick View with nested department folders, empty prompt, and selected preview' do
        parent = create(:department, company: organization, name: 'Ops Parent')
        child = create(:department, company: organization, name: 'Ops Child', parent_department: parent)
        selected = create(:assignment, company: organization, department: child, title: 'Quick View Assignment', tagline: 'Keep ops humming.')
        create(:assignment_outcome, assignment: selected, description: 'Answer tickets same day')
        other = create(:assignment, company: organization, title: 'Other Quick View Assignment')

        get organization_assignments_path(organization, view: 'quick_view')
        expect(response).to have_http_status(:success)
        expect(response.body).to include('assignments-quick-view-layout')
        expect(response.body).to include('quick-view-rail-col')
        expect(response.body).to include('quick-view-folder')
        expect(response.body).to include('quick-view-folder__chevron')
        expect(response.body).to include('<details')
        expect(response.body).to include('Ops Parent')
        expect(response.body).to include('Ops Child')
        expect(response.body).to include('No Department')
        expect(response.body).to include('Quick View Assignment')
        expect(response.body).to include('Other Quick View Assignment')
        expect(response.body).to include('Select an assignment to preview it here.')
        expect(response.body).to include(quick_view_organization_assignment_path(organization, selected))
        expect(response.body).to include(organization_department_path(organization, parent))
        expect(response.body).to include(organization_department_path(organization, child))
        expect(response.body).to include('bi-link-45deg')
        expect(response.body).to match(/quick-view-folder__summary[^>]*data-depth="0"[^>]*>[\s\S]*?Ops Parent/)
        expect(response.body).to match(/quick-view-folder__summary[^>]*data-depth="1"[^>]*>[\s\S]*?Ops Child/)
        expect(response.body).to include('(0/1)')
        expect(response.body).to include('(1)')
        expect(response.body).not_to include('Keep ops humming.')
        expect(response.body).not_to include('Ops Parent > Ops Child')

        get organization_assignments_path(organization, view: 'quick_view', assignment: selected.id)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Keep ops humming.')
        expect(response.body).to include('Answer tickets same day')
        expect(response.body).to include('Open full page')
        expect(response.body).to include(organization_assignment_path(organization, selected))
        expect(response.body).to include('is-selected')
        expect(response.body).to include('data-depth="2"')
        doc = Nokogiri::HTML(response.body)
        open_folders = doc.css('details[open]').map(&:text)
        expect(open_folders.any? { |text| text.include?('Ops Parent') }).to eq(true)
        expect(open_folders.any? { |text| text.include?('Ops Child') }).to eq(true)

        get quick_view_organization_assignment_path(organization, selected),
            headers: { 'Turbo-Frame' => 'assignments_quick_view' }
        expect(response).to have_http_status(:success)
        expect(response.body).to include('assignments_quick_view')
        expect(response.body).to include('Quick View Assignment')
        expect(response.body).to include('Open full page')

        get quick_view_organization_assignment_path(organization, selected)
        expect(response).to redirect_to(organization_assignments_path(organization, view: 'quick_view', assignment: selected.id))
      end

      it 'offers Quick View on customize view and applies it back to the index' do
        get customize_view_organization_assignments_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('view_quick_view')
        expect(response.body).to include('Quick View')

        patch update_view_organization_assignments_path(organization),
              params: { view: 'quick_view', spotlight: 'none' }
        expect(response).to redirect_to(organization_assignments_path(organization, view: 'quick_view', spotlight: 'none'))
      end

      it 'filters the index to my current and possible assignments' do
        held = create(:assignment, company: organization, title: 'Held Assignment')
        create(:assignment_tenure, teammate: person_teammate, assignment: held, anticipated_energy_percentage: 40)
        tenure = create(:employment_tenure, company: organization, company_teammate: person_teammate)
        on_position = create(:assignment, company: organization, title: 'Position Required Assignment')
        create(:position_assignment, position: tenure.position, assignment: on_position, assignment_type: 'required')
        unrelated = create(:assignment, company: organization, title: 'Unrelated Assignment')

        get organization_assignments_path(organization, membership: 'current')
        expect(response).to have_http_status(:success)
        expect(response.body).to include(held.title)
        expect(response.body).not_to include(on_position.title)
        expect(response.body).not_to include(unrelated.title)

        get organization_assignments_path(organization, membership: 'possible')
        expect(response).to have_http_status(:success)
        expect(response.body).to include(held.title)
        expect(response.body).to include(on_position.title)
        expect(response.body).not_to include(unrelated.title)
      end

      it 'shows object lens header with page help and suggest-assignment control for non-creators' do
        get organization_assignments_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Switch object')
        expect(response.body).to include('Switch page type')
        expect(response.body).to include('assignmentsListPageHelp')
        expect(response.body).to include('Goal of this page')
        expect(response.body).to include('aria-label="Suggest New Assignment"')
        expect(response.body).to include('title="Suggest New Assignment"')
        expect(response.body).to include(new_organization_maap_assignment_create_path(organization))
        expect(response.body).to include('Create New Assignment')
        expect(response.body).to include('Suggest New Assignment')
        expect(response.body).to include('Other Assignment tools:')
        expect(response.body).to include('Proposed Assignments')
        expect(response.body).to include('dropdown-item disabled')
        expect(response.body).to include('bi-exclamation-triangle')
        expect(response.body).to include('You need permission to create Assignments.')
      end

      it 'shows Other Assignment tools with Assignment Flows when user can view assignment flows' do
        get organization_assignments_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Other Assignment tools:')
        expect(response.body).to include('Assignment Flows')
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access to index' do
        get organization_assignments_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Assignments')
      end
    end

    context 'by-department spotlight and positions column on index' do
      before do
        person_teammate
        sign_in_as_teammate_for_request(person, organization)
      end

      let!(:spotlight_department) { create(:department, company: organization, name: 'Engineering Spotlight') }
      let!(:department_linked_assignment) { create(:assignment, company: organization, department: spotlight_department) }

      it 'links each department name in the by-department spotlight to the department show page in a new tab' do
        get organization_assignments_path(organization)
        expect(response).to have_http_status(:success)

        doc = Nokogiri::HTML(response.body)
        href = organization_department_path(organization, spotlight_department)
        link = doc.at_css(%(a[href="#{href}"]))
        expect(link).to be_present
        expect(link['target']).to eq('_blank')
        expect(link['rel']).to be_present
        expect(link['rel'].split).to include('noopener', 'noreferrer')
        expect(link.text).to include('Engineering Spotlight')
      end

      it 'shows a positions summary with title and position counts, show details, and show less when the assignment has position assignments' do
        position_major_level = create(:position_major_level)
        pl1 = create(:position_level, position_major_level: position_major_level, level: '1.0')
        pl2 = create(:position_level, position_major_level: position_major_level, level: '2.0')
        shared_title = create(:title, company: organization, position_major_level: position_major_level)
        pos_one = create(:position, title: shared_title, position_level: pl1)
        pos_two = create(:position, title: shared_title, position_level: pl2)
        assign_with_positions = create(:assignment, company: organization)
        create(:position_assignment, position: pos_one, assignment: assign_with_positions)
        create(:position_assignment, position: pos_two, assignment: assign_with_positions)

        get organization_assignments_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('1 title, 2 positions')
        expect(response.body).to include('Show details')
        expect(response.body).to include('Show less')
        expect(response.body).to include('assignments-index-positions-details')
      end
    end
  end

  describe 'GET /organizations/:organization_id/assignments/:id' do
    context 'when user is a regular teammate' do
      before do
        person_teammate
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'allows access to show' do
        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include(assignment.title)
        expect(response.body).to include("Who has viewed this")
        expect(response.body).to include("/view_history")
        expect(response.body).to include("item_type=Assignment")
        expect(response.body).to include("item_id=#{assignment.id}")
      end

      it 'uses an assignment switcher header with page help and an edit dropdown' do
        other = create(:assignment, company: organization, title: 'Zebra Duty')
        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Switch assignment')
        expect(response.body).to include('assignmentShowPageHelp')
        expect(response.body).to include('Goal of this page')
        expect(response.body).to include(organization_assignment_path(organization, other))
        expect(response.body).to include('All proposed edits (0)')
        expect(response.body).to include('aria-label="Edit or suggest edit"')
        expect(response.body).to include('Suggest Edit')
        expect(response.body).to include(new_organization_assignment_maap_proposal_path(organization, assignment))
        expect(response.body).to include('You need employment management permissions or admin access to edit assignments')
        expect(response.body).to include('dropdown-item text-muted disabled')
      end

      it 'shows a disabled manage-ability-milestones edit control next to the abilities header' do
        ability = create(:ability, company: organization, name: 'Communication')
        create(:assignment_ability, assignment: assignment, ability: ability, milestone_level: 2)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Ability Milestones required to be qualified to take on')
        expect(response.body).to include('aria-label="Manage Ability Milestones"')
        expect(response.body).to include('disabled')
        expect(response.body).to include('You need employment management permissions or admin access to manage ability milestones')
        expect(response.body).not_to include("href=\"#{organization_assignment_ability_milestones_path(organization, assignment)}\"")
      end

      it 'renders the assignment accountability flow section' do
        downstream = create(:assignment, company: organization, title: 'Downstream Role')
        create(:assignment_supply_relationship, supplier_assignment: assignment, consumer_assignment: downstream, company: organization)

        get organization_assignment_path(organization, assignment)

        expect(response.body).to include('Assignment Accountability Flow')
        expect(response.body).to include('assignment-accountability-flow')
        expect(response.body).to include('assignment-accountability-flow#exportPng')
        expect(response.body).to include('assignment-accountability-flow#exportSvg')
        expect(response.body).to include('Downstream Role')
      end

      it 'shows teammate lens CTA to the 1-by-1 assignment page and omits Associated Goals on catalog show' do
        get organization_assignment_path(organization, assignment)
        lens_href = organization_teammate_assignment_path(organization, person_teammate, assignment)
        expect(response.body).to include(lens_href)
        expect(response.body).to include('btn-outline-secondary btn-sm w-100')
        expect(response.body).not_to include('Associated Goals')
      end

      it 'renders Public Kudos card with links to filtered observations wall' do
        get organization_assignment_path(organization, assignment)
        expect(response.body).to include('Public Kudos')
        expect(response.body).to include('rateable_type=Assignment')
        expect(response.body).to include("rateable_id=#{assignment.id}")
        expect(response.body).to include('view=wall')
      end

      it 'renders linked OG Clarity Library documents beside the handbook' do
        document = create(:document, :with_text_block, :linked_to_assignment,
                          organization: organization,
                          owner: person_teammate,
                          assignment: assignment,
                          title: 'Frontline SOP',
                          body: 'Keep the lobby calm.')

        get organization_assignment_path(organization, assignment)

        expect(response).to have_http_status(:success)
        expect(response.body).to include("Clarity docs for Assignment")
        expect(response.body).to include(assignment.title)
        expect(response.body).to include('Frontline SOP')
        expect(response.body).to include(organization_clarity_document_path(organization, document))
        expect(response.body).to include('Keep the lobby calm.')
        expect(response.body).to include('markdown-content')
        expect(response.body).to include(organization_clarity_documents_path(organization))
        expect(response.body).to include('bi-box-arrow-up-right')
        expect(response.body).to include('target="_blank"')
        expect(response.body).not_to include('Browse OG Clarity Library')
        # Compact react: thumbs affordance after body; form collapsed until click
        expect(response.body).to include('bi-hand-thumbs-up')
        expect(response.body).to include('bi-hand-thumbs-down')
        expect(response.body).to include('data-hover-popover')
        expect(response.body).to include('relevant, up-to-date, and trustworthy')
        expect(response.body).to include("clarity-document-reaction-form-#{document.id}")
        expect(response.body.index('Keep the lobby calm.')).to be < response.body.index("clarity-document-reaction-#{document.id}")
        expect(response.body).to include(organization_clarity_document_reactions_path(organization, document))
      end

      it 'hides the handbook blob when a viewable Playbook/Handbook Clarity doc is linked' do
        assignment.update!(handbook: 'Legacy handbook blob UniqueBlobPhrase')
        create(:document, :with_text_block, :linked_to_assignment,
               organization: organization,
               owner: person_teammate,
               assignment: assignment,
               kind: 'playbook',
               title: 'Desk Playbook',
               body: 'Prefer this handbook doc.')

        get organization_assignment_path(organization, assignment)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Desk Playbook')
        expect(response.body).to include('Prefer this handbook doc.')
        expect(response.body).not_to include('UniqueBlobPhrase')
      end

      it 'hides the handbook blob even when only a restricted Playbook/Handbook doc is linked' do
        assignment.update!(handbook: 'VisibleLegacyHandbookBlob')
        create(:document, :with_text_block, :linked_to_assignment, :owner_only,
               organization: organization,
               owner: admin_teammate,
               assignment: assignment,
               kind: 'playbook',
               title: 'Secret Playbook',
               body: 'Owners only body.')

        get organization_assignment_path(organization, assignment)

        expect(response).to have_http_status(:success)
        expect(response.body).not_to include('VisibleLegacyHandbookBlob')
        expect(response.body).not_to include('Secret Playbook')
        expect(response.body).to include('restricted Clarity document')
      end

      it 'renders view switcher' do
        get organization_assignment_path(organization, assignment)
        expect(response.body).to include('Organization View')
        expect(response.body).to include('Public View')
      end

      it 'shows disabled edit and archive options for non-admin users' do
        get organization_assignment_path(organization, assignment)
        expect(response.body).to include('Edit Assignment')
        # Assignments are archived, not deleted; view switcher shows disabled "Archive assignment" when no permission
        expect(response.body).to include('Archive assignment')
      end

      it 'shows current holders section when there are active tenures' do
        teammate1 = create(:teammate, person: create(:person), organization: organization)
        teammate2 = create(:teammate, person: create(:person), organization: organization)
        create(:assignment_tenure, teammate: teammate1, assignment: assignment, started_at: 1.month.ago, ended_at: nil, anticipated_energy_percentage: 50)
        create(:assignment_tenure, teammate: teammate2, assignment: assignment, started_at: 2.months.ago, ended_at: nil, anticipated_energy_percentage: 75)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Current Holders of This Assignment')
        expect(response.body).to include(teammate1.person.display_name)
        expect(response.body).to include(teammate2.person.display_name)
        expect(response.body).to include('(50%)')
        expect(response.body).to include('(75%)')
      end

      it 'shows current holders without percentage when anticipated_energy_percentage is nil' do
        teammate1 = create(:teammate, person: create(:person), organization: organization)
        create(:assignment_tenure, teammate: teammate1, assignment: assignment, started_at: 1.month.ago, ended_at: nil, anticipated_energy_percentage: nil)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Current Holders of This Assignment')
        expect(response.body).to include(teammate1.person.display_name)
        expect(response.body).not_to match(/\(nil%\)/)
      end

      it 'sorts current holders by last name, preferred name, first name' do
        # Create teammates with different names to test sorting
        # Test that sorting works by last name first, then preferred name, then first name
        person1 = create(:person, last_name: 'Zebra', first_name: 'Alice')
        person2 = create(:person, last_name: 'Apple', first_name: 'Robert')
        person3 = create(:person, last_name: 'Apple', first_name: 'Charles')
        person4 = create(:person, last_name: 'Apple', first_name: 'David')
        
        # Set preferred names directly in database to avoid validation issues
        Person.where(id: person2.id).update_all(preferred_name: 'Bob')
        Person.where(id: person3.id).update_all(preferred_name: 'Charlie')
        Person.where(id: person1.id).update_all(preferred_name: nil)
        Person.where(id: person4.id).update_all(preferred_name: nil)
        
        # Reload to get updated values
        person1.reload
        person2.reload
        person3.reload
        person4.reload
        
        teammate1 = create(:teammate, person: person1, organization: organization)
        teammate2 = create(:teammate, person: person2, organization: organization)
        teammate3 = create(:teammate, person: person3, organization: organization)
        teammate4 = create(:teammate, person: person4, organization: organization)
        
        create(:assignment_tenure, teammate: teammate1, assignment: assignment, started_at: 1.month.ago, ended_at: nil)
        create(:assignment_tenure, teammate: teammate2, assignment: assignment, started_at: 1.month.ago, ended_at: nil)
        create(:assignment_tenure, teammate: teammate3, assignment: assignment, started_at: 1.month.ago, ended_at: nil)
        create(:assignment_tenure, teammate: teammate4, assignment: assignment, started_at: 1.month.ago, ended_at: nil)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        
        # Get the actual order from the controller
        holders = assigns(:current_holders)
        expect(holders.length).to eq(4)
        
        # Get sorted keys for verification
        sorted_keys = holders.map do |h|
          p = h.person
          [p.last_name.to_s.downcase, p.preferred_name.to_s.downcase, p.first_name.to_s.downcase]
        end
        
        # Verify the list is sorted correctly
        expect(sorted_keys).to eq(sorted_keys.sort)
        
        # Verify specific order: Apple/Bob, Apple/Charlie, Apple/David, Zebra/Alice
        # Apple should come before Zebra
        apple_indices = holders.each_with_index.select { |h, _| h.person.last_name == 'Apple' }.map(&:last)
        zebra_index = holders.each_with_index.find { |h, _| h.person.last_name == 'Zebra' }&.last
        
        expect(apple_indices.max).to be < zebra_index
      end

      it 'shows no current holders message when there are no active tenures' do
        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Current Holders of This Assignment')
        expect(response.body).to include('No current holders')
      end

      it 'lists teams that need this assignment between holders and accountability flow' do
        required_team = create(:team, company: organization, name: 'Core Squad')
        nice_team = create(:team, company: organization, name: 'Orbit Crew')
        create(:team_assignment_need, team: required_team, assignment: assignment, need_type: 'required')
        create(:team_assignment_need, :nice_to_have, team: nice_team, assignment: assignment)

        get organization_assignment_path(organization, assignment)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Teams That Need This Assignment')
        expect(response.body).to include('Required for the team')
        expect(response.body).to include('Nice-to-have for the team')
        expect(response.body).to include('Core Squad')
        expect(response.body).to include('Orbit Crew')
        expect(response.body).to include(organization_team_path(organization, required_team))
        expect(response.body.index('Current Holders of This Assignment')).to be < response.body.index('Teams That Need This Assignment')
        expect(response.body.index('Teams That Need This Assignment')).to be < response.body.index('Assignment Accountability Flow')
      end

      it 'shows an empty state when no teams need the assignment' do
        get organization_assignment_path(organization, assignment)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Teams That Need This Assignment')
        expect(response.body).to include('No teams currently list this assignment as a need.')
      end

      it 'shows analytics section with all metrics' do
        teammate1 = create(:teammate, person: create(:person), organization: organization)
        teammate2 = create(:teammate, person: create(:person), organization: organization)
        teammate3 = create(:teammate, person: create(:person), organization: organization)
        
        # Create some tenures
        create(:assignment_tenure, teammate: teammate1, assignment: assignment, started_at: 3.months.ago, ended_at: 1.month.ago)
        create(:assignment_tenure, teammate: teammate2, assignment: assignment, started_at: 2.months.ago, ended_at: nil, anticipated_energy_percentage: 50)
        create(:assignment_tenure, teammate: teammate3, assignment: assignment, started_at: 1.month.ago, ended_at: nil, anticipated_energy_percentage: 75)
        
        # Create some finalized check-ins
        manager_teammate_for_check_in = create(:company_teammate, person: create(:person), organization: organization)
        finalized_teammate = create(:company_teammate, person: create(:person), organization: organization)
        check_in1 = create(:assignment_check_in, teammate: teammate1, assignment: assignment, check_in_started_on: 2.months.ago, official_check_in_completed_at: 2.months.ago, official_rating: 'meeting', manager_completed_by_teammate: manager_teammate_for_check_in, finalized_by_teammate: finalized_teammate)
        check_in2 = create(:assignment_check_in, teammate: teammate2, assignment: assignment, check_in_started_on: 1.month.ago, official_check_in_completed_at: 1.month.ago, official_rating: 'exceeding', manager_completed_by_teammate: manager_teammate_for_check_in, finalized_by_teammate: finalized_teammate)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Analytics')
        expect(response.body).to include('Teammates with Tenure')
        expect(response.body).to include('Total Finalized Check-ins')
        expect(response.body).to include('Active Assignment Tenures')
        expect(response.body).to include('Average Anticipated Energy')
        expect(response.body).to include('Most Popular Official Rating')
      end

      it 'shows expectation alignment score when two people have finalized check-ins with both ratings' do
        teammate1 = create(:teammate, person: create(:person), organization: organization)
        teammate2 = create(:teammate, person: create(:person), organization: organization)
        manager_teammate_for_check_in = create(:company_teammate, person: create(:person), organization: organization)
        finalized_teammate = create(:company_teammate, person: create(:person), organization: organization)

        create(
          :assignment_check_in,
          :officially_completed,
          teammate: teammate1,
          assignment: assignment,
          employee_rating: "meeting",
          manager_rating: "meeting",
          official_check_in_completed_at: 1.week.ago,
          manager_completed_by_teammate: manager_teammate_for_check_in,
          finalized_by_teammate: finalized_teammate
        )
        create(
          :assignment_check_in,
          :officially_completed,
          teammate: teammate2,
          assignment: assignment,
          employee_rating: "meeting",
          manager_rating: "exceeding",
          official_check_in_completed_at: 1.week.ago,
          manager_completed_by_teammate: manager_teammate_for_check_in,
          finalized_by_teammate: finalized_teammate
        )
        AssignmentSurveys::ExpectationAlignmentScore.recalculate!(assignment: assignment)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include("Expectation Alignment Score")
        expect(response.body).to include("/ 100")
        expect(response.body).to include("Emp/mgr agreement")
        expect(response.body).to include("U/P/R feedback")
        expect(response.body).to include("Fresh (&lt;90 days)")
        expect(response.body).to include("Refresh")
        expect(response.body).to include("expectation-alignment-gauge")
      end

      it 'hides expectation alignment score for regular teammates when not yet calculated' do
        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).not_to include("Not calculated yet")
      end

      it 'queues expectation alignment score refresh for MAAP managers' do
        manager_teammate
        sign_in_as_teammate_for_request(manager, organization)

        expect {
          post refresh_expectation_alignment_score_organization_assignment_path(organization, assignment)
        }.to have_enqueued_job(AssignmentExpectationAlignmentScoreRefreshJob).with(assignment.id)

        expect(response).to redirect_to(organization_assignment_path(organization, assignment))
        follow_redirect!
        expect(response.body).to include("Expectation Alignment Score")
        expect(response.body).to include("Not calculated yet")
      end

      it 'shows message for popular ratings when less than 5 teammates have finalized check-ins' do
        teammate1 = create(:teammate, person: create(:person), organization: organization)
        teammate2 = create(:teammate, person: create(:person), organization: organization)
        
        manager_teammate_for_check_in = create(:company_teammate, person: create(:person), organization: organization)
        finalized_teammate = create(:company_teammate, person: create(:person), organization: organization)
        check_in1 = create(:assignment_check_in, teammate: teammate1, assignment: assignment, check_in_started_on: 1.month.ago, official_check_in_completed_at: 1.month.ago, official_rating: 'meeting', manager_completed_by_teammate: manager_teammate_for_check_in, finalized_by_teammate: finalized_teammate)
        check_in2 = create(:assignment_check_in, teammate: teammate2, assignment: assignment, check_in_started_on: 2.months.ago, official_check_in_completed_at: 2.months.ago, official_rating: 'exceeding', manager_completed_by_teammate: manager_teammate_for_check_in, finalized_by_teammate: finalized_teammate)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('These analytics will be available once 5 or more teammates have had a finalized check-in.')
      end

      it 'shows most popular rating when 6 or more teammates have finalized check-ins' do
        teammates = 6.times.map { create(:teammate, person: create(:person), organization: organization) }
        
        manager_teammate_for_check_in = create(:company_teammate, person: create(:person), organization: organization)
        finalized_teammate = create(:company_teammate, person: create(:person), organization: organization)
        # Create 4 check-ins with 'meeting' rating and 2 with 'exceeding'
        teammates[0..3].each do |teammate|
          create(:assignment_check_in, teammate: teammate, assignment: assignment, check_in_started_on: 1.month.ago, official_check_in_completed_at: 1.month.ago, official_rating: 'meeting', manager_completed_by_teammate: manager_teammate_for_check_in, finalized_by_teammate: finalized_teammate)
        end
        teammates[4..5].each do |teammate|
          create(:assignment_check_in, teammate: teammate, assignment: assignment, check_in_started_on: 1.month.ago, official_check_in_completed_at: 1.month.ago, official_rating: 'exceeding', manager_completed_by_teammate: manager_teammate_for_check_in, finalized_by_teammate: finalized_teammate)
        end

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('assignment-official-rating-pie-chart')
        expect(response.body).not_to include('These analytics will be available once 5 or more teammates have had a finalized check-in.')
      end

      it 'calculates average anticipated energy correctly' do
        teammate1 = create(:teammate, person: create(:person), organization: organization)
        teammate2 = create(:teammate, person: create(:person), organization: organization)
        teammate3 = create(:teammate, person: create(:person), organization: organization)
        
        create(:assignment_tenure, teammate: teammate1, assignment: assignment, started_at: 1.month.ago, ended_at: nil, anticipated_energy_percentage: 50)
        create(:assignment_tenure, teammate: teammate2, assignment: assignment, started_at: 1.month.ago, ended_at: nil, anticipated_energy_percentage: 75)
        create(:assignment_tenure, teammate: teammate3, assignment: assignment, started_at: 1.month.ago, ended_at: nil, anticipated_energy_percentage: 25)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        # Average should be (50 + 75 + 25) / 3 = 50.0
        expect(response.body).to include('50.0%')
      end

      it 'shows positions section when there are position assignments' do
        position_major_level = create(:position_major_level)
        title = create(:title, company: organization, position_major_level: position_major_level)
        position_level = create(:position_level, position_major_level: position_major_level)
        position = create(:position, title: title, position_level: position_level)
        create(:position_assignment, position: position, assignment: assignment, assignment_type: 'required', min_estimated_energy: 20, max_estimated_energy: 40)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Positions that Require or Suggest This Assignment')
        expect(response.body).to include(position.display_name)
        expect(response.body).to include('(20%-40%)')
      end

      it 'shows required positions with energy percentage suffix' do
        position_major_level = create(:position_major_level)
        title = create(:title, company: organization, position_major_level: position_major_level)
        position_level1 = create(:position_level, position_major_level: position_major_level, level: '1.0')
        position_level2 = create(:position_level, position_major_level: position_major_level, level: '2.0')
        position1 = create(:position, title: title, position_level: position_level1)
        position2 = create(:position, title: title, position_level: position_level2)
        
        create(:position_assignment, position: position1, assignment: assignment, assignment_type: 'required', min_estimated_energy: 10, max_estimated_energy: 30)
        create(:position_assignment, position: position2, assignment: assignment, assignment_type: 'required', min_estimated_energy: 25)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Required Positions (2)')
        expect(response.body).to include(position1.display_name)
        expect(response.body).to include('(10%-30%)')
        expect(response.body).to include(position2.display_name)
        expect(response.body).to include('(25%+)')
      end

      it 'shows suggested positions with energy percentage suffix' do
        position_major_level = create(:position_major_level)
        title = create(:title, company: organization, position_major_level: position_major_level)
        position_level = create(:position_level, position_major_level: position_major_level)
        position = create(:position, title: title, position_level: position_level)
        create(:position_assignment, position: position, assignment: assignment, assignment_type: 'suggested', max_estimated_energy: 50)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Suggested Positions (1)')
        expect(response.body).to include(position.display_name)
        expect(response.body).to include('(up to 50%)')
      end

      it 'shows both required and suggested positions when both exist' do
        position_major_level = create(:position_major_level)
        title = create(:title, company: organization, position_major_level: position_major_level)
        position_level1 = create(:position_level, position_major_level: position_major_level, level: '1.0')
        position_level2 = create(:position_level, position_major_level: position_major_level, level: '2.0')
        required_position = create(:position, title: title, position_level: position_level1)
        suggested_position = create(:position, title: title, position_level: position_level2)
        
        create(:position_assignment, position: required_position, assignment: assignment, assignment_type: 'required', min_estimated_energy: 20, max_estimated_energy: 40)
        create(:position_assignment, position: suggested_position, assignment: assignment, assignment_type: 'suggested', min_estimated_energy: 10, max_estimated_energy: 20)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Required Positions (1)')
        expect(response.body).to include('Suggested Positions (1)')
        expect(response.body).to include(required_position.display_name)
        expect(response.body).to include(suggested_position.display_name)
      end

      it 'does not show positions section when there are no position assignments' do
        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).not_to include('Positions that Require or Suggest This Assignment')
      end

      context 'when assignment has outcomes' do
        let!(:outcome) do
          create(:assignment_outcome, assignment: assignment, description: 'Ship features on time', outcome_type: 'quantitative')
        end

        it 'displays outcome description so it can be copied (outcome text is not a link)' do
          get organization_assignment_path(organization, assignment)
          expect(response).to have_http_status(:success)
          expect(response.body).to include('Ship features on time')
        end

        it 'renders outcome description as markdown' do
          outcome.update!(description: '**Bold outcome**')
          get organization_assignment_path(organization, assignment)
          expect(response).to have_http_status(:success)
          expect(response.body).to include('<strong>Bold outcome</strong>')
        end

        it 'shows Required Activities/Outputs grouping and hides the required_activities blob' do
          create(:assignment_outcome, :activity_or_output, assignment: assignment)
          assignment.update!(required_activities: "LegacyRequiredActivitiesBlobPhrase")

          get organization_assignment_path(organization, assignment)

          expect(response).to have_http_status(:success)
          expect(response.body).to include('Required Activities/Outputs')
          expect(response.body).to include('assignment-outcome--activity_or_output')
          expect(response.body).not_to match(/badge[^>]*>\s*Required Activity\/Output/)
          expect(response.body).to include('Publish the weekly customer brief')
          expect(response.body).not_to include('LegacyRequiredActivitiesBlobPhrase')
          expect(response.body).not_to include('We will be transitioning these to activity-based outcomes.')
        end
      end

      it 'links positions to their show pages' do
        position_major_level = create(:position_major_level)
        title = create(:title, company: organization, position_major_level: position_major_level)
        position_level = create(:position_level, position_major_level: position_major_level)
        position = create(:position, title: title, position_level: position_level)
        create(:position_assignment, position: position, assignment: assignment, assignment_type: 'required')

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        # Position's company is the title's organization
        expect(response.body).to include(organization_position_path(position.company, position))
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access to show' do
        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include(assignment.title)
      end

      it 'renders view switcher with all options enabled' do
        get organization_assignment_path(organization, assignment)
        expect(response.body).to include('Organization View')
        expect(response.body).to include('Public View')
        expect(response.body).to include('Manage Ability Milestones')
        expect(response.body).to include('Edit Assignment')
        expect(response.body).to include('Archive assignment')
      end

      context 'when assignment has outcomes' do
        let!(:outcome_no_config) do
          create(:assignment_outcome, assignment: assignment, description: 'Outcome with no config', outcome_type: 'quantitative',
            progress_report_url: nil, management_relationship_filter: nil, team_relationship_filter: nil, consumer_assignment_filter: nil)
        end
        let!(:outcome_with_config) do
          create(:assignment_outcome, assignment: assignment, description: 'Outcome with config', outcome_type: 'sentiment',
            progress_report_url: 'https://example.com/report')
        end

        it 'shows a gear icon linking to outcome settings for each outcome' do
          get organization_assignment_path(organization, assignment)
          expect(response).to have_http_status(:success)
          expect(response.body).to include('bi-gear')
          expect(response.body).to include('Outcome settings')
          expect(response.body).not_to include("Add add&#39;l config")
          expect(response.body).not_to include("Modify/View add&#39;l config")
          expect(response.body).to include(edit_organization_assignment_assignment_outcome_path(organization, assignment, outcome_no_config))
          expect(response.body).to include(edit_organization_assignment_assignment_outcome_path(organization, assignment, outcome_with_config))
        end

        it 'displays outcome description as plain text (not wrapped in a link)' do
          get organization_assignment_path(organization, assignment)
          expect(response.body).to include('Outcome with no config')
          expect(response.body).to include('Outcome with config')
          # Each outcome edit path should appear only once (for the gear), not for the description
          expect(response.body.scan(edit_organization_assignment_assignment_outcome_path(organization, assignment, outcome_no_config)).size).to eq(1)
          expect(response.body.scan(edit_organization_assignment_assignment_outcome_path(organization, assignment, outcome_with_config)).size).to eq(1)
        end
      end
    end

    context 'when user is a regular teammate without MAAP permission' do
      before do
        person_teammate
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'still shows the outcome settings gear' do
        outcome = create(:assignment_outcome, assignment: assignment, description: 'Visible outcome')
        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('bi-gear')
        expect(response.body).to include(edit_organization_assignment_assignment_outcome_path(organization, assignment, outcome))
      end
    end

    context 'when user is manager with employment permissions' do
      before do
        manager_teammate
        sign_in_as_teammate_for_request(manager, organization)
      end

      it 'shows enabled edit option but disabled delete option' do
        get organization_assignment_path(organization, assignment)
        expect(response.body).to include('Edit Assignment')
        expect(response.body).to include('Manage Ability Milestones')
      end

      it 'clusters an edit dropdown in the show header next to page help' do
        get organization_assignment_path(organization, assignment)
        expect(response.body).to include('aria-label="Edit or suggest edit"')
        expect(response.body).to include('Suggest Edit')
        expect(response.body).to include('Edit')
        expect(response.body).to include(edit_organization_assignment_path(organization, assignment))
        expect(response.body).to include(new_organization_assignment_maap_proposal_path(organization, assignment))
        expect(response.body).to include('assignmentShowPageHelp')
      end

      it 'links the abilities header edit control to manage ability milestones' do
        ability = create(:ability, company: organization, name: 'Communication')
        create(:assignment_ability, assignment: assignment, ability: ability, milestone_level: 2)

        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Ability Milestones required to be qualified to take on')
        expect(response.body).to include(organization_assignment_ability_milestones_path(organization, assignment))
        expect(response.body).to include('aria-label="Manage Ability Milestones"')
      end
    end
  end

  describe 'archiving' do
    context 'when user is manager with MAAP permissions' do
      before do
        manager_teammate
        sign_in_as_teammate_for_request(manager, organization)
      end

      describe 'GET archive' do
        it 'renders archive confirmation page' do
          get archive_organization_assignment_path(organization, assignment)
          expect(response).to have_http_status(:success)
          expect(response.body).to include('Archive Assignment')
          expect(response.body).to include(assignment.title)
        end
      end

      describe 'PATCH execute_archive' do
        it 'archives assignment when archivable and redirects to show' do
          expect(assignment.archivable?).to be true
          patch execute_archive_organization_assignment_path(organization, assignment)
          expect(response).to redirect_to(organization_assignment_path(organization, assignment))
          expect(assignment.reload.archived?).to be true
        end

        it 'system-closes open check-ins for the archived assignment' do
          teammate_for_check_in = create(:teammate, organization: organization)
          open_check_in = create(
            :assignment_check_in,
            teammate: teammate_for_check_in,
            assignment: assignment,
            shared_notes: 'In progress',
            official_check_in_completed_at: nil,
            official_rating: nil
          )

          patch execute_archive_organization_assignment_path(organization, assignment)

          expect(assignment.reload.archived?).to be true
          open_check_in.reload
          expect(open_check_in).to be_closed
          expect(open_check_in.official_rating).to be_nil
          expect(open_check_in.shared_notes).to include(AssignmentCheckIn::SYSTEM_CLOSE_DUE_TO_ARCHIVE_NOTE)
          expect(open_check_in.finalized_by_teammate).to eq(manager_teammate)
        end

        it 'redirects back with alert when not archivable' do
          teammate_for_tenure = create(:teammate, organization: organization)
          create(:assignment_tenure, assignment: assignment, teammate: teammate_for_tenure, started_at: 1.day.ago, ended_at: nil)
          expect(assignment.reload.archivable?).to be false
          patch execute_archive_organization_assignment_path(organization, assignment)
          expect(response).to have_http_status(:redirect)
          expect(assignment.reload.archived?).to be false
        end
      end

      describe 'PATCH restore' do
        before { assignment.update_columns(deleted_at: 1.day.ago) }

        it 'restores assignment and redirects to show' do
          patch restore_organization_assignment_path(organization, assignment)
          expect(response).to redirect_to(organization_assignment_path(organization, assignment))
          expect(assignment.reload.archived?).to be false
        end
      end

      describe 'bulk archive actions' do
        let!(:position_assignment) do
          position_major_level = create(:position_major_level)
          title = create(:title, company: organization, position_major_level: position_major_level)
          position_level = create(:position_level, position_major_level: position_major_level)
          position = create(:position, title: title, position_level: position_level)
          create(:position_assignment, position: position, assignment: assignment)
        end
        let!(:active_tenure) do
          teammate = create(:teammate, organization: organization)
          create(:assignment_tenure, assignment: assignment, teammate: teammate, started_at: 1.week.ago, ended_at: nil)
        end

        describe 'GET archive danger zone' do
          it 'shows bulk action forms when blockers exist' do
            get archive_organization_assignment_path(organization, assignment)
            expect(response).to have_http_status(:success)
            expect(response.body).to include('Danger zone')
            expect(response.body).to include('Bulk remove from positions')
            expect(response.body).to include('Bulk close assignment tenures')
          end
        end

        describe 'PATCH bulk_remove_from_positions' do
          it 'removes position assignments and redirects back to archive' do
            patch bulk_remove_from_positions_organization_assignment_path(organization, assignment),
                  params: { confirm_bulk_remove_from_positions: '1' }

            expect(response).to redirect_to(archive_organization_assignment_path(organization, assignment))
            expect(flash[:notice]).to include('Removed this assignment from 1 position')
            expect(assignment.position_assignments.reload).to be_empty
          end

          it 'requires confirmation checkbox' do
            patch bulk_remove_from_positions_organization_assignment_path(organization, assignment)

            expect(response).to redirect_to(archive_organization_assignment_path(organization, assignment))
            expect(flash[:alert]).to include('Confirmation required')
            expect(assignment.position_assignments.reload).to be_present
          end
        end

        describe 'PATCH bulk_close_assignment_tenures' do
          it 'closes active tenures, creates snapshots, and redirects back to archive' do
            expect do
              patch bulk_close_assignment_tenures_organization_assignment_path(organization, assignment),
                    params: { confirm_bulk_close_assignment_tenures: '1' }
            end.to change(MaapSnapshot, :count).by(1)

            expect(response).to redirect_to(archive_organization_assignment_path(organization, assignment))
            expect(flash[:notice]).to include('Closed 1 active tenure')
            expect(active_tenure.reload.ended_at).to be_present
          end

          it 'requires confirmation checkbox' do
            patch bulk_close_assignment_tenures_organization_assignment_path(organization, assignment)

            expect(response).to redirect_to(archive_organization_assignment_path(organization, assignment))
            expect(flash[:alert]).to include('Confirmation required')
            expect(active_tenure.reload.ended_at).to be_nil
          end
        end
      end

      context 'when user has MAAP but not employment management permissions' do
        let(:maap_only_teammate) do
          create(:teammate, :unassigned_employee, person: create(:person), organization: organization,
                 can_manage_maap: true, can_manage_employment: false)
        end
        let!(:position_assignment) do
          position_major_level = create(:position_major_level)
          title = create(:title, company: organization, position_major_level: position_major_level)
          position_level = create(:position_level, position_major_level: position_major_level)
          position = create(:position, title: title, position_level: position_level)
          create(:position_assignment, position: position, assignment: assignment)
        end

        before do
          maap_only_teammate
          sign_in_as_teammate_for_request(maap_only_teammate.person, organization)
        end

        it 'shows disabled bulk buttons with permission tooltip' do
          get archive_organization_assignment_path(organization, assignment)
          expect(response).to have_http_status(:success)
          expect(response.body).to include('Bulk remove from positions')
          expect(response.body).to include('employment management permissions')
          expect(response.body).not_to include('confirm_bulk_remove_from_positions')
        end

        it 'denies bulk remove request' do
          patch bulk_remove_from_positions_organization_assignment_path(organization, assignment),
                params: { confirm_bulk_remove_from_positions: '1' }

          expect(response).to have_http_status(:redirect)
          expect(assignment.position_assignments.reload).to be_present
        end
      end
    end

    context 'when assignment is archived' do
      before do
        assignment.update_columns(deleted_at: 1.day.ago)
        person_teammate
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'show page displays archived banner' do
        get organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Archived as of')
      end
    end
  end

  describe 'GET /organizations/:organization_id/assignments (index) with show_archived' do
    let(:company) { create(:organization, :company) }
    let(:assignment_in_index) { create(:assignment, company: company, title: 'Visible Assignment') }
    let!(:archived_in_index) do
      create(:assignment, company: company, title: 'Archived One').tap { |a| a.update_columns(deleted_at: 1.day.ago) }
    end
    let(:teammate_in_company) { create(:teammate, person: person, organization: company) }

    before do
      assignment_in_index
      teammate_in_company
      sign_in_as_teammate_for_request(person, company)
    end

    it 'excludes archived assignments by default' do
      get organization_assignments_path(company)
      expect(response).to have_http_status(:success)
      list = assigns(:assignments).to_a
      expect(list).not_to include(archived_in_index)
      expect(list).to include(assignment_in_index)
    end

    it 'includes archived assignments when show_archived=1' do
      get organization_assignments_path(company, show_archived: '1')
      expect(response).to have_http_status(:success)
      list = assigns(:assignments).to_a
      expect(list).to include(archived_in_index, assignment_in_index)
    end
  end

  describe 'GET /organizations/:organization_id/assignments/new' do
    context 'when user is a regular teammate' do
      before do
        person_teammate
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'denies access' do
        get new_organization_assignment_path(organization)
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
      end
    end

    context 'when user is manager with employment permissions' do
      before do
        manager_teammate
        sign_in_as_teammate_for_request(manager, organization)
      end

      it 'allows access' do
        get new_organization_assignment_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('New Assignment')
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access' do
        get new_organization_assignment_path(organization)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('New Assignment')
      end
    end
  end

  describe 'GET /organizations/:organization_id/assignments with department filters' do
    let!(:department1) { create(:department, company: organization) }
    let!(:department2) { create(:department, company: organization) }
    let!(:department3) { create(:department, company: organization) }
    let!(:assignment_dept1) { create(:assignment, company: organization, department: department1) }
    let!(:assignment_dept2) { create(:assignment, company: organization, department: department2) }
    let!(:assignment_no_dept) { create(:assignment, company: organization, department: nil) }
    let!(:other_assignment) { create(:assignment, company: organization, department: department3) }

    before do
      person_teammate
      sign_in_as_teammate_for_request(person, organization)
    end

    it 'returns assignments from selected departments' do
      get organization_assignments_path(organization, departments: "#{department1.id},#{department2.id}")
      
      expect(response).to have_http_status(:success)
      assignments = assigns(:assignments).to_a
      
      expect(assignments).to include(assignment_dept1, assignment_dept2)
      expect(assignments).not_to include(assignment_no_dept, other_assignment)
    end

    it 'returns assignments from company (nil department) when "none" is selected' do
      get organization_assignments_path(organization, departments: 'none')
      
      expect(response).to have_http_status(:success)
      assignments = assigns(:assignments).to_a
      
      expect(assignments).to include(assignment_no_dept)
      expect(assignments).not_to include(assignment_dept1, assignment_dept2)
    end

    it 'returns assignments from both company and departments when both are selected' do
      get organization_assignments_path(organization, departments: "none,#{department1.id}")
      
      expect(response).to have_http_status(:success)
      assignments = assigns(:assignments).to_a
      
      expect(assignments).to include(assignment_no_dept, assignment_dept1)
      expect(assignments).not_to include(assignment_dept2, other_assignment)
    end
  end

  describe 'POST /organizations/:organization_id/assignments' do
    let(:valid_params) do
      {
        assignment: {
          title: 'Test Assignment',
          tagline: 'Test tagline',
          version_type: 'ready'
        }
      }
    end

    context 'when user is a regular teammate' do
      before do
        person_teammate
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'denies access' do
        assignment # Ensure assignment exists
        initial_count = Assignment.count
        post organization_assignments_path(organization), params: valid_params
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
        expect(Assignment.count).to eq(initial_count) # No new assignment created
      end
    end

    context 'when user is manager with employment permissions' do
      before do
        manager_teammate
        sign_in_as_teammate_for_request(manager, organization)
      end

      it 'allows access and creates assignment' do
        expect {
          post organization_assignments_path(organization), params: valid_params
        }.to change(Assignment, :count).by(1)
        
        expect(response).to have_http_status(:redirect)
        expect(Assignment.last.title).to eq('Test Assignment')
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access and creates assignment' do
        expect {
          post organization_assignments_path(organization), params: valid_params
        }.to change(Assignment, :count).by(1)
        
        expect(response).to have_http_status(:redirect)
        expect(Assignment.last.title).to eq('Test Assignment')
      end
    end
  end

  describe 'GET /organizations/:organization_id/assignments/:id/edit' do
    context 'when user is a regular teammate' do
      before do
        person_teammate
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'denies access' do
        get edit_organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
      end
    end

    context 'when user is manager with employment permissions' do
      before do
        manager_teammate
        sign_in_as_teammate_for_request(manager, organization)
      end

      it 'allows access and renders edit form' do
        get edit_organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Edit Assignment')
        expect(response.body).to include(assignment.title)
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access and renders edit form without HAML errors' do
        create(:assignment_outcome, assignment: assignment, description: 'Ship features on time')
        get edit_organization_assignment_path(organization, assignment)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Edit Assignment')
        expect(response.body).to include(assignment.title)
        expect(response.body).to include('Required Activity/Output')
        expect(response.body).to include('Type is defaulted automatically')
        expect(response.body).not_to include('name="assignment[handbook]"')
        expect(response.body).not_to include('name="assignment[required_activities]"')
        # This test will catch HAML syntax errors like indentation issues
      end
    end
  end

  describe 'PATCH /organizations/:organization_id/assignments/:id' do
    let(:update_params) do
      {
        assignment: {
          title: 'Updated Assignment',
          tagline: assignment.tagline,
          version_type: 'clarifying'
        }
      }
    end

    context 'when user is a regular teammate' do
      before do
        person_teammate
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'denies access' do
        patch organization_assignment_path(organization, assignment), params: update_params
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
        expect(assignment.reload.title).not_to eq('Updated Assignment')
      end
    end

    context 'when user is manager with employment permissions' do
      before do
        manager_teammate
        sign_in_as_teammate_for_request(manager, organization)
      end

      it 'allows access and updates assignment' do
        patch organization_assignment_path(organization, assignment), params: update_params
        expect(response).to have_http_status(:redirect)
        assignment.reload
        expect(response).to redirect_to(organization_assignment_path(organization, assignment))
        expect(flash[:notice]).to eq('Assignment was successfully updated.')
        expect(assignment.title).to eq('Updated Assignment')
      end

      it 'redirects to edit page with flash alert on validation failure' do
        invalid_params = {
          assignment: {
            title: '', # Invalid: title is required
            tagline: assignment.tagline,
            version_type: 'clarifying'
          }
        }
        
        patch organization_assignment_path(organization, assignment), params: invalid_params
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(edit_organization_assignment_path(organization, assignment))
        expect(flash[:alert]).to be_present
        expect(flash[:alert]).to include('Failed to update assignment')
        expect(assignment.reload.title).not_to eq('')
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access and updates assignment' do
        patch organization_assignment_path(organization, assignment), params: update_params
        expect(response).to have_http_status(:redirect)
        assignment.reload
        expect(response).to redirect_to(organization_assignment_path(organization, assignment))
        expect(flash[:notice]).to eq('Assignment was successfully updated.')
        expect(assignment.title).to eq('Updated Assignment')
      end

      it 'redirects to edit page with flash alert on validation failure' do
        invalid_params = {
          assignment: {
            title: '', # Invalid: title is required
            tagline: assignment.tagline,
            version_type: 'clarifying'
          }
        }
        
        patch organization_assignment_path(organization, assignment), params: invalid_params
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(edit_organization_assignment_path(organization, assignment))
        expect(flash[:alert]).to be_present
        expect(flash[:alert]).to include('Failed to update assignment')
        expect(assignment.reload.title).not_to eq('')
      end
    end
  end

  describe 'DELETE /organizations/:organization_id/assignments/:id' do
    let!(:assignment_to_delete) { create(:assignment, company: organization) }

    context 'when user is a regular teammate' do
      before do
        person_teammate
        sign_in_as_teammate_for_request(person, organization)
      end

      it 'denies access' do
        delete organization_assignment_path(organization, assignment_to_delete)
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
        expect(Assignment.exists?(assignment_to_delete.id)).to be true
      end
    end

    context 'when user is manager with employment permissions' do
      let(:manager_without_maap) { create(:teammate, person: manager, organization: organization, can_manage_employment: true, can_manage_maap: false) }
      
      before do
        manager_without_maap
        sign_in_as_teammate_for_request(manager, organization)
      end

      it 'denies access (only admins can destroy)' do
        delete organization_assignment_path(organization, assignment_to_delete)
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
        expect(Assignment.exists?(assignment_to_delete.id)).to be true
      end
    end

    context 'when user is admin' do
      before do
        admin_teammate
        sign_in_as_teammate_for_request(admin, organization)
      end

      it 'allows access and destroys assignment' do
        expect {
          delete organization_assignment_path(organization, assignment_to_delete)
        }.to change(Assignment, :count).by(-1)
        
        expect(response).to have_http_status(:redirect)
        expect(Assignment.exists?(assignment_to_delete.id)).to be false
      end
    end
  end

  describe 'GET /organizations/:organization_id/assignments with major_version filter' do
    let!(:assignment_v1) { create(:assignment, company: organization, semantic_version: '1.0.0', title: 'Assignment v1') }
    let!(:assignment_v1_2) { create(:assignment, company: organization, semantic_version: '1.2.3', title: 'Assignment v1.2') }
    let!(:assignment_v2) { create(:assignment, company: organization, semantic_version: '2.0.0', title: 'Assignment v2') }
    let!(:assignment_v0) { create(:assignment, company: organization, semantic_version: '0.1.0', title: 'Assignment v0') }

    before do
      person_teammate
      sign_in_as_teammate_for_request(person, organization)
    end

    it 'filters by major version 1' do
      get organization_assignments_path(organization, major_version: 1)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Assignment v1')
      expect(response.body).to include('Assignment v1.2')
      expect(response.body).not_to include('Assignment v2')
      expect(response.body).not_to include('Assignment v0')
    end

    it 'filters by major version 2' do
      get organization_assignments_path(organization, major_version: 2)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Assignment v2')
      expect(response.body).not_to include('Assignment v1')
      expect(response.body).not_to include('Assignment v1.2')
      expect(response.body).not_to include('Assignment v0')
    end

    it 'filters by major version 0' do
      get organization_assignments_path(organization, major_version: 0)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Assignment v0')
      expect(response.body).not_to include('Assignment v1')
      expect(response.body).not_to include('Assignment v1.2')
      expect(response.body).not_to include('Assignment v2')
    end

    it 'shows all assignments when major_version is empty' do
      get organization_assignments_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Assignment v1')
      expect(response.body).to include('Assignment v1.2')
      expect(response.body).to include('Assignment v2')
      expect(response.body).to include('Assignment v0')
    end
  end
end

