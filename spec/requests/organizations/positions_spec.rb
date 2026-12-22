require 'rails_helper'

RSpec.describe 'Organizations::Positions', type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:title) { create(:title, company: organization) }
  let(:position_level) { create(:position_level, position_major_level: title.position_major_level) }

  before do
    create(:teammate, person: person, organization: organization)
    sign_in_as_teammate_for_request(person, organization)
  end

  describe 'GET /organizations/:organization_id/positions' do
    let!(:position_level_1) { create(:position_level, position_major_level: title.position_major_level, level: '1.1') }
    let!(:position_level_2) { create(:position_level, position_major_level: title.position_major_level, level: '1.2') }
    let!(:position_level_3) { create(:position_level, position_major_level: title.position_major_level, level: '1.3') }
    let!(:position_level_4) { create(:position_level, position_major_level: title.position_major_level, level: '2.1') }
    
    let!(:position_v1) { create(:position, title: title, position_level: position_level_1, semantic_version: '1.0.0') }
    let!(:position_v1_2) { create(:position, title: title, position_level: position_level_2, semantic_version: '1.2.3') }
    let!(:position_v2) { create(:position, title: title, position_level: position_level_3, semantic_version: '2.0.0') }
    let!(:position_v0) { create(:position, title: title, position_level: position_level_4, semantic_version: '0.1.0') }

    it 'filters by major version 1' do
      get organization_positions_path(organization, major_version: 1)
      expect(response).to have_http_status(:success)
      positions = controller.instance_variable_get(:@positions)
      expect(positions).to include(position_v1, position_v1_2)
      expect(positions).not_to include(position_v2, position_v0)
    end

    it 'filters by major version 2' do
      get organization_positions_path(organization, major_version: 2)
      expect(response).to have_http_status(:success)
      positions = controller.instance_variable_get(:@positions)
      expect(positions).to include(position_v2)
      expect(positions).not_to include(position_v1, position_v1_2, position_v0)
    end

    it 'filters by major version 0' do
      get organization_positions_path(organization, major_version: 0)
      expect(response).to have_http_status(:success)
      positions = controller.instance_variable_get(:@positions)
      expect(positions).to include(position_v0)
      expect(positions).not_to include(position_v1, position_v1_2, position_v2)
    end

    it 'shows all positions when major_version is empty' do
      get organization_positions_path(organization)
      expect(response).to have_http_status(:success)
      positions = controller.instance_variable_get(:@positions)
      expect(positions).to include(position_v1, position_v1_2, position_v2, position_v0)
    end

    it 'renders Customize View in the header and Other position tools callout with levels and downloads for employed teammates' do
      teammate = person.company_teammates.find_by!(organization: organization)
      teammate.update!(first_employed_at: 1.year.ago, last_terminated_at: nil)

      get organization_positions_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).not_to include('More actions')
      expect(response.body).to include('Customize View')
      expect(response.body).to include(customize_view_organization_positions_path(organization))
      expect(response.body).to include('Other Position tools:')
      expect(response.body).to include('Position levels')
      expect(response.body).to include(organization_position_major_levels_path(organization))
      expect(response.body).to include('Download positions (CSV)')
      expect(response.body).to include('Download titles (CSV)')
      expect(response.body).to include(download_organization_bulk_downloads_path(organization, type: 'positions'))
      expect(response.body).to include(download_organization_bulk_downloads_path(organization, type: 'titles'))
    end

    it 'includes a link icon next to departments that links to the department show page' do
      department = create(:department, company: organization, name: 'Engineering')
      title_in_dept = create(:title, company: organization, department: department,
        position_major_level: title.position_major_level, external_title: 'Engineer')
      create(:position, title: title_in_dept, position_level: position_level_1, semantic_version: '1.0.0')

      get organization_positions_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization_department_path(organization, department))
      expect(response.body).to include('bi-link-45deg')
    end

    it 'shows major level with info icon and tooltip for position_major_level description' do
      pml = title.position_major_level
      pml.update!(description: 'Individual contributor levels')

      get organization_positions_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(pml.major_level.to_s)
      expect(response.body).to include('bi-info-circle')
      expect(response.body).to include('data-bs-toggle="tooltip"')
      expect(response.body).to include('Individual contributor levels')
    end

    it 'includes archive link for positions when user can archive' do
      CompanyTeammate.find_by!(person: person, organization: organization).update!(can_manage_maap: true)
      get organization_positions_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('bi-archive')
      expect(response.body).to include(archive_organization_position_path(organization, position_v1))
    end

    it 'shows the standard spotlight footer with quick filters' do
      get organization_positions_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Modify Filters')
      expect(response.body).to include('btn-group-xs')
      expect(response.body).to include('spotlight-footer-quick-filter')
      expect(response.body).to include('Titles with 3 positions')
      expect(response.body).to include('Positions with Assignments')
      expect(response.body).to include('spotlight-footer-popover')
      expect(assigns(:current_spotlight)).to eq('none')
      expect(response.body).to include('All')
    end

    it 'keeps the spotlight footer when spotlight is none and renders bodies when selected' do
      get organization_positions_path(organization, spotlight: 'none')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Modify Filters')
      expect(assigns(:current_spotlight)).to eq('none')

      get organization_positions_path(organization, spotlight: 'high_assignment_count')
      expect(response).to have_http_status(:success)
      expect(assigns(:current_spotlight)).to eq('high_assignment_count')
      expect(response.body).to include('With assignments')
      expect(response.body).to include('Highest assignment counts')

      get organization_positions_path(organization, spotlight: 'recently_created')
      expect(response).to have_http_status(:success)
      expect(assigns(:current_spotlight)).to eq('recently_created')
      expect(response.body).to include('Created in last 30 days')
      expect(response.body).to include('Most recently created')
    end

    it 'defaults to List view and keeps Quick View available' do
      get organization_positions_path(organization)
      expect(response).to have_http_status(:success)
      expect(assigns(:current_view)).to eq('table')
      expect(response.body).to include('Quick View')
      expect(response.body).not_to include('positions-quick-view-layout')
      expect(response.body).to include(title.external_title)
    end

    it 'renders nested department Quick View with title and position selection' do
      parent = create(:department, company: organization, name: 'Position Parent')
      child = create(:department, company: organization, name: 'Position Child', parent_department: parent)
      nested_title = create(:title, company: organization, department: child,
                                    position_major_level: title.position_major_level,
                                    external_title: 'Nested Quick Title')
      nested_level = create(:position_level, position_major_level: title.position_major_level, level: '9.1')
      nested_position = create(:position, title: nested_title, position_level: nested_level,
                                         position_summary: 'Nested position summary')
      required_assignment = create(:assignment, company: organization, title: 'Required Quick Assignment')
      create(:position_assignment, :required, position: nested_position, assignment: required_assignment)
      create(:title, company: organization, position_major_level: title.position_major_level,
                     external_title: 'Unfiled Quick Title').tap do |unfiled_title|
        create(:position, title: unfiled_title, position_level: position_level_1)
      end

      get organization_positions_path(organization, view: 'quick_view')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('positions-quick-view-layout')
      expect(response.body).to include('quick-view-folder')
      expect(response.body).to include('Position Parent')
      expect(response.body).to include('Position Child')
      expect(response.body).to include('No Department')
      expect(response.body).to include('Nested Quick Title')
      expect(response.body).to include(quick_view_organization_title_path(organization, nested_title))
      expect(response.body).to include(quick_view_organization_position_path(organization, nested_position))
      expect(response.body).to include('Select a title or position to preview it here.')
      expect(response.body).not_to include('Required Quick Assignment')

      get organization_positions_path(organization, view: 'quick_view', qv_title: nested_title.id)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Nested Quick Title')
      expect(response.body).to include('Major level')
      expect(response.body).to include('Open full page')
      expect(response.body).to include(organization_title_path(organization, nested_title))
      expect(response.body).to include('is-selected')

      get organization_positions_path(organization, view: 'quick_view', position: nested_position.id)
      expect(response).to have_http_status(:success)
      expect(response.body).to include(nested_position.display_name)
      expect(response.body).to include('Required Quick Assignment')
      expect(response.body).to include('Open full page')
      expect(response.body).to include(organization_position_path(organization, nested_position))
      expect(response.body).to include('is-selected')

      get quick_view_organization_position_path(organization, nested_position),
          headers: { 'Turbo-Frame' => 'positions_quick_view' }
      expect(response).to have_http_status(:success)
      expect(response.body).to include('positions_quick_view')
      expect(response.body).to include(nested_position.display_name)
      expect(response.body).to include('Required Quick Assignment')

      get quick_view_organization_position_path(organization, nested_position)
      expect(response).to redirect_to(organization_positions_path(organization, view: 'quick_view', position: nested_position.id))

      get quick_view_organization_title_path(organization, nested_title),
          headers: { 'Turbo-Frame' => 'positions_quick_view' }
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Nested Quick Title')
      expect(response.body).to include('Open full page')

      get quick_view_organization_title_path(organization, nested_title)
      expect(response).to redirect_to(organization_positions_path(organization, view: 'quick_view', qv_title: nested_title.id))
    end

    it 'keeps Quick View available from customize view' do
      get customize_view_organization_positions_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('view_quick_view')
      expect(response.body).to include('Quick View')

      patch update_view_organization_positions_path(organization),
            params: { view: 'quick_view', spotlight: 'none' }
      expect(response).to have_http_status(:redirect)
      expect(response.location).to include('view=quick_view')

      get organization_positions_path(organization, view: 'quick_view')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('positions-quick-view-layout')
    end

    it 'filters titles by position count via quick filter' do
      get organization_positions_path(organization, titles_position_count: 'less_than_3')
      expect(response).to have_http_status(:success)
      titles = assigns(:titles)
      expect(titles).to be_empty

      incomplete = create(:title, company: organization, position_major_level: title.position_major_level,
                          external_title: 'Only One Level')
      create(:position, title: incomplete, position_level: position_level_1)

      get organization_positions_path(organization, titles_position_count: 'less_than_3')
      expect(response).to have_http_status(:success)
      expect(assigns(:titles).map(&:id)).to include(incomplete.id)
      expect(assigns(:titles).map(&:id)).not_to include(title.id)
    end

    context 'fill missing levels control' do
      let(:incomplete_title) do
        create(:title, company: organization, position_major_level: title.position_major_level,
               external_title: 'Incomplete Role')
      end
      let!(:source_position) do
        create(:position, title: incomplete_title, position_level: position_level_1)
      end

      before do
        create_list(:position_assignment, 2, :required, position: source_position)
      end

      it 'shows a subtle missing-levels note without the fill button when user cannot manage maap' do
        get organization_positions_path(organization)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('3 of 4 levels missing')
        expect(response.body).not_to include('Fill 3 missing levels')
        expect(response.body).to include(organization_position_major_level_path(organization, title.position_major_level))
      end

      context 'when user can manage maap' do
        before do
          CompanyTeammate.find_by!(person: person, organization: organization).update!(can_manage_maap: true)
        end

        it 'shows a fill button with the missing level count when incomplete and source qualifies' do
          get organization_positions_path(organization)

          expect(response).to have_http_status(:success)
          expect(response.body).to include('3 of 4 levels missing')
          expect(response.body).to include('Fill 3 missing levels')
          expect(response.body).to include(clone_positions_organization_title_path(organization, incomplete_title))
        end

        it 'shows muted complete message when all levels are filled' do
          # title already has positions on levels 1.1, 1.2, 1.3, 2.1 — all levels for that major
          get organization_positions_path(organization)

          expect(response).to have_http_status(:success)
          expect(response.body).to include('All 4 position levels filled')
        end

        it 'shows muted message when source lacks enough required assignments' do
          source_position.position_assignments.destroy_all
          create(:position_assignment, :required, position: source_position)

          get organization_positions_path(organization)

          expect(response).to have_http_status(:success)
          expect(response.body).not_to include('Fill 3 missing levels')
          expect(response.body).to include('Source needs at least 2 required assignments')
        end
      end
    end
  end

  describe 'GET /organizations/:organization_id/positions/:id' do
    let(:position) { create(:position, title: title, position_level: position_level) }

    it 'displays Department and shows department link when title has a department' do
      department = create(:department, company: organization, name: 'Product')
      title_with_dept = create(:title, company: organization, department: department,
        position_major_level: title.position_major_level, external_title: 'Product Manager')
      position_with_dept = create(:position, title: title_with_dept, position_level: position_level)

      get organization_position_path(organization, position_with_dept)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Department')
      expect(response.body).to include('Product')
      expect(response.body).to include(organization_department_path(organization, department))
    end

    it 'displays Department section with placeholder when title has no department' do
      get organization_position_path(organization, position)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Department')
    end

    it 'shows major and minor level definitions inline in the Spotlight position level section' do
      pml = title.position_major_level
      pml.update!(description: 'Major ladder description inline')
      position.position_level.update!(level: '2.2')

      get organization_position_path(organization, position)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Position Level')
      expect(response.body).to include("#{pml.major_level}.* = Major ladder description inline")
      expect(response.body).to include('*.2 = Established / solid experience')
    end

    it 'renders header position switcher with display name (title - major.minor)' do
      get organization_position_path(organization, position)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(position.display_name)
      expect(response.body).to include('Company-wide')
      expect(response.body).to include('Switch position')
    end

    it 'shows Spotlight audit footer with PaperTrail link for Position' do
      get organization_position_path(organization, position)

      expect(response.body).to include('Created by ')
      expect(response.body).to include('Last updated by ')
      expect(response.body).to include('View full change history')
      expect(response.body).to include('item_type=Position')
      expect(response.body).to include("item_id=#{position.id}")
      expect(response.body).to include("Who has viewed this")
      expect(response.body).to include("/view_history")
      expect(response.body).to include("item_type=Position")
      expect(response.body).to include("item_id=#{position.id}")
    end

    it 'lists another position in the header switcher when multiple exist' do
      level_a = create(:position_level, position_major_level: title.position_major_level, level: '3.1')
      level_b = create(:position_level, position_major_level: title.position_major_level, level: '3.2')
      primary = create(:position, title: title, position_level: level_a)
      other = create(:position, title: title, position_level: level_b)

      get organization_position_path(organization, primary)

      expect(response.body).to include(other.display_name)
      expect(response.body).to include(organization_position_path(organization, other))
    end

    it 'renders the position assignment reliance network when the position has assignments' do
      assignment = create(:assignment, company: organization, title: 'Networked Assignment')
      create(:position_assignment, position: position, assignment: assignment, assignment_type: 'required')

      get organization_position_path(organization, position)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Position assignment reliance network')
      expect(response.body).to include('assignment-accountability-flow')
      expect(response.body).to include('data-assignment-accountability-flow-highlight-tiers-value')
      expect(response.body).to include('assignment-accountability-flow#exportPng')
      expect(response.body).to include('assignment-accountability-flow#exportSvg')
    end

    it 'renders the Position Expectation Alignment Score card' do
      get organization_position_path(organization, position)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Position Expectation Alignment Score')
      expect(response.body).to include('Not calculated yet')
      expect(response.body).not_to include('bi-arrow-clockwise')
    end

    it 'renders Position pathing below Employees and above the reliance network' do
      assignment = create(:assignment, company: organization, title: 'Networked Assignment')
      create(:position_assignment, position: position, assignment: assignment, assignment_type: 'required')

      get organization_position_path(organization, position)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Position pathing')
      expect(response.body).to include('Positions before')
      expect(response.body).to include('Positions after')
      expect(response.body).to include('This position')
      employees_idx = response.body.index('Employees with this Position')
      pathing_idx = response.body.index('Position pathing')
      reliance_idx = response.body.index('Position assignment reliance network')
      expect(employees_idx).to be < pathing_idx
      expect(pathing_idx).to be < reliance_idx
    end

    it 'shows a manager-only note with title link in Employees with this Position' do
      viewer = person.company_teammates.find_by!(organization: organization)
      report_person = create(:person)
      report_teammate = create(:teammate, person: report_person, organization: organization)
      other_position = create(:position, title: title, position_level: create(:position_level, position_major_level: title.position_major_level))
      create(:employment_tenure,
        teammate: report_teammate,
        company: organization,
        position: other_position,
        manager_teammate: viewer,
        ended_at: nil)

      get organization_position_path(organization, position)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('This section is only visible by managers')
      expect(response.body).to include(organization_title_path(organization, title))
      expect(response.body).to include(title.display_name)
    end

    context 'when the position is the exit level with an outbound title path' do
      let(:major) { title.position_major_level }
      let(:level_l1) { create(:position_level, position_major_level: major, level: '2.1') }
      let(:level_l2) { create(:position_level, position_major_level: major, level: '2.2') }
      let(:level_l3) { create(:position_level, position_major_level: major, level: '2.3') }
      let!(:pos_l1) { create(:position, title: title, position_level: level_l1) }
      let!(:pos_l2) { create(:position, title: title, position_level: level_l2) }
      let!(:pos_l3) { create(:position, title: title, position_level: level_l3) }
      let(:dest_major) { create(:position_major_level, major_level: 3, set_name: "Dest-#{SecureRandom.hex(4)}") }
      let(:dest_title) { create(:title, company: organization, position_major_level: dest_major, external_title: 'Staff Engineer') }
      let(:dest_level) { create(:position_level, position_major_level: dest_major, level: '3.1') }
      let!(:dest_pos) { create(:position, title: dest_title, position_level: dest_level) }

      before do
        create(:title_path, from_title: title, to_title: dest_title, path_type: 'natural_progression')
      end

      it 'shows the previous same-title level and the earliest destination position' do
        get organization_position_path(organization, pos_l3)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Position pathing')
        expect(response.body).to include('This position')
        expect(response.body).to include(pos_l2.display_name)
        expect(response.body).to include(dest_pos.display_name)
        expect(response.body).to include('Natural progression')
        expect(response.body).to include("left_position_id=#{pos_l2.id}")
        expect(response.body).to include("right_position_id=#{pos_l3.id}")
        expect(response.body).to include("left_position_id=#{pos_l3.id}")
        expect(response.body).to include("right_position_id=#{dest_pos.id}")
        expect(response.body).to include('Compare these positions')
        expect(response.body).to include('Neighborhood')
        expect(response.body).to include("position-title-paths-graph-#{pos_l3.id}")
        expect(response.body).to include('arranged by major level')
      end
    end

    context 'when the exit-level title is an end-cap' do
      let(:level_l3) { create(:position_level, position_major_level: title.position_major_level, level: '2.3') }
      let!(:pos_l3) { create(:position, title: title, position_level: level_l3) }

      before { title.update!(end_cap: true) }

      it 'explains end-cap and links to the other three ways to grow' do
        get organization_position_path(organization, pos_l3)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('end-cap title')
        expect(response.body).to include('no defined business need')
        expect(response.body).to include('Grow by experiences')
        expect(response.body).to include('Grow by abilities')
        expect(response.body).to include('Grow by goals')
      end
    end

    context 'when the viewer can manage MAAP and a score is cached' do
      before do
        CompanyTeammate.find_by!(person: person, organization: organization).update!(can_manage_maap: true)
        assignment = create(:assignment, company: organization, title: 'Aligned Assignment')
        create(:position_assignment, :required, position: position, assignment: assignment)
        create(:assignment_outcome, assignment: assignment)
        2.times do
          create(:assignment_ability,
                 assignment: assignment,
                 ability: create(:ability, company: organization, created_by: person, updated_by: person),
                 milestone_level: 2)
        end
        Positions::ExpectationAlignmentScore.recalculate!(position: position)
      end

      it 'shows the score, per-assignment breakdown, and refresh control' do
        get organization_position_path(organization, position)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Position Expectation Alignment Score')
        expect(response.body).to include('/ 100')
        expect(response.body).to include('Aligned Assignment')
        expect(response.body).to include('Required assignments')
        expect(response.body).to include('Refresh')
      end

      it 'queues a refresh when posting refresh_expectation_alignment_score' do
        expect {
          post refresh_expectation_alignment_score_organization_position_path(organization, position)
        }.to have_enqueued_job(PositionExpectationAlignmentScoreRefreshJob).with(position.id)

        expect(response).to redirect_to(organization_position_path(organization, position))
      end
    end
  end

  describe 'GET /organizations/:organization_id/positions/:id/job_description' do
    let(:position) { create(:position, title: title, position_level: position_level) }

    it 'renders job description successfully' do
      title.update!(position_summary: 'Title-level blueprint summary')
      position.update!(position_summary: 'Position-level blueprint summary')

      get job_description_organization_position_path(organization, position)
      expect(response).to have_http_status(:success)
      expect(response.body).to include(position.display_name)
      expect(response.body).to include('Summary:')
      expect(response.body).to include('Title-level blueprint summary')
      expect(response.body).to include('Position-level blueprint summary')
      expect(response.body).to include('Current source for Job Description HR fields')
      expect(response.body).to include('These fields use the first available source')
      expect(response.body).to include('Use Seat if exists:')
      expect(response.body).to include('N/A')
      expect(response.body).to include('Seat can be configured for a teammate')
      expect(response.body).to include('using this')
      expect(response.body).to include('Click to Configure')
      expect(response.body).to include(edit_organization_company_preference_path(organization))
      expect(response.body).to include('Work environment:')
      expect(response.body).to include('jd-print-ready')
      expect(response.body).to include("&#39;s Gruuv")
      expect(response.body).to include('jd-print-letterhead')
    end

    it 'links Title and Position when no combined summary is available' do
      title.update!(position_summary: nil)
      position.update!(position_summary: nil)

      get job_description_organization_position_path(organization, position)

      expect(response).to have_http_status(:success)
      expect(response.body).to match(%r{No summary provided on the <a[^>]*>Title</a> or the specific <a[^>]*>Position</a>})
      expect(response.body).to include(organization_title_path(organization, title))
      expect(response.body).to include(organization_position_path(organization, position))
    end

    it 'shows Additional Abilities required section when position has direct milestone requirements' do
      ability = create(:ability, company: organization, created_by: person, updated_by: person, name: 'Collaboration')
      create(:position_ability, position: position, ability: ability, milestone_level: 2)

      get job_description_organization_position_path(organization, position)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Additional Abilities required')
      expect(response.body).to include('Collaboration')
      expect(response.body).to include('needing Abilities such as')
      expect(response.body).to include('Required Abilities (skills, knowledge, and behaviors)')
      expect(response.body).to include('Milestone 2 (Advanced)')
      expect(response.body).to include('Also required directly by the position.')
    end

    it 'shows Required Abilities with assignment sources from required assignments' do
      ability = create(
        :ability,
        company: organization,
        created_by: person,
        updated_by: person,
        name: 'Widget Craft',
        description: 'Skill for making widgets.',
        milestone_2_description: 'Builds widgets alone.'
      )
      assignment = create(:assignment, company: organization, title: 'Build Widget')
      create(:position_assignment, :required, position: position, assignment: assignment)
      create(:assignment_ability, assignment: assignment, ability: ability, milestone_level: 2)

      get job_description_organization_position_path(organization, position)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Required Abilities (skills, knowledge, and behaviors)')
      expect(response.body).to include('Widget Craft')
      expect(response.body).to include('Skill for making widgets.')
      expect(response.body).to include('Milestone 2 (Advanced)')
      expect(response.body).to include('Builds widgets alone.')
      expect(response.body).to include('Assignments that require at least this milestone:')
      expect(response.body).to include('Build Widget')
      expect(response.body).to include(organization_ability_path(organization, ability))
    end

    it 'does not show Additional Abilities required section when position has no direct milestone requirements' do
      get job_description_organization_position_path(organization, position)

      expect(response).to have_http_status(:success)
      expect(response.body).not_to include('Additional Abilities required')
      expect(response.body).not_to include('Required Abilities (skills, knowledge, and behaviors)')
    end
  end

  describe 'position archiving' do
    let(:organization) { create(:organization, :company) }
    let(:position) { create(:position, title: title, position_level: position_level) }

    before do
      CompanyTeammate.find_by!(person: person, organization: organization).update!(can_manage_maap: true)
    end

    describe 'GET archive' do
      it 'renders archive confirmation page' do
        get archive_organization_position_path(organization, position)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Archive Position')
        expect(response.body).to include('What happens when you archive')
      end
    end

    describe 'PATCH execute_archive' do
      it 'archives position when archivable and redirects to show' do
        expect(position.archivable?).to be true
        patch execute_archive_organization_position_path(organization, position)
        expect(response).to redirect_to(organization_position_path(organization, position))
        expect(position.reload.archived?).to be true
      end

      it 'redirects back with alert when not archivable' do
        create(:position_assignment, position: position, assignment: create(:assignment, company: organization), assignment_type: 'required')
        expect(position.reload.archivable?).to be false
        patch execute_archive_organization_position_path(organization, position)
        expect(response).to have_http_status(:redirect)
        expect(position.reload.archived?).to be false
      end
    end

    describe 'PATCH restore' do
      before { position.update_columns(deleted_at: 1.day.ago) }

      it 'restores position and redirects to show' do
        patch restore_organization_position_path(organization, position)
        expect(response).to redirect_to(organization_position_path(organization, position))
        expect(position.reload.archived?).to be false
      end
    end

    it 'show page displays archived banner when position is archived' do
      position.update_columns(deleted_at: 1.day.ago)
      get organization_position_path(organization, position)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Archived as of')
    end
  end

  describe 'GET /organizations/:organization_id/positions (index) with show_archived' do
    let!(:archived_position) do
      create(:position, title: title, position_level: position_level).tap { |p| p.update_columns(deleted_at: 1.day.ago) }
    end
    let!(:visible_position) { create(:position, title: title, position_level: create(:position_level, position_major_level: title.position_major_level)) }

    it 'excludes archived positions by default' do
      get organization_positions_path(organization)
      expect(response).to have_http_status(:success)
      titles = controller.instance_variable_get(:@titles)
      position_ids = titles.flat_map { |t| t.positions.map(&:id) }
      expect(position_ids).not_to include(archived_position.id)
      expect(position_ids).to include(visible_position.id)
    end

    it 'includes archived positions when show_archived=1' do
      get organization_positions_path(organization, show_archived: '1')
      expect(response).to have_http_status(:success)
      titles = controller.instance_variable_get(:@titles)
      position_ids = titles.flat_map { |t| t.positions.map(&:id) }
      expect(position_ids).to include(archived_position.id, visible_position.id)
    end

    it 'excludes archived titles by default and includes them when show_archived=1' do
      archived_title = create(:title, company: organization, position_major_level: title.position_major_level, external_title: 'Archived Title Only')
      archived_title.update_columns(deleted_at: 1.day.ago)

      get organization_positions_path(organization)
      titles = controller.instance_variable_get(:@titles)
      expect(titles.map(&:id)).not_to include(archived_title.id)

      get organization_positions_path(organization, show_archived: '1')
      titles = controller.instance_variable_get(:@titles)
      expect(titles.map(&:id)).to include(archived_title.id)
    end
  end
end

