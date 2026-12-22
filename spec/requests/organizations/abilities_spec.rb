require 'rails_helper'

RSpec.describe 'Organizations::Abilities', type: :request do
  let(:organization) { create(:organization, :company, name: 'Test Company') }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: organization, can_manage_maap: true) }

  before do
    teammate # Ensure teammate is created with can_manage_maap: true
    sign_in_as_teammate_for_request(person, organization)
    # Temporarily disable PaperTrail for request tests to avoid controller_info issues
    PaperTrail.enabled = false
  end

  after do
    # Re-enable PaperTrail after tests
    PaperTrail.enabled = true
  end

  describe 'POST /organizations/:organization_id/abilities' do
    context 'when form is submitted with valid data' do
      it 'creates the ability successfully' do
        post organization_abilities_path(organization), params: {
          ability: {
            name: 'Test Ability',
            description: 'Test Description',
            organization_id: organization.id,
            version_type: 'ready',
            milestone_1_description: 'Basic understanding',
            milestone_2_description: 'Intermediate skills',
            milestone_3_description: 'Advanced proficiency',
            milestone_4_description: 'Expert level',
            milestone_5_description: 'Master level'
          }
        }

        if response.status != 302
          puts "Response status: #{response.status}"
          puts "Response body: #{response.body}"
        end

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(organization_ability_path(organization, Ability.last))
        expect(Ability.last.name).to eq('Test Ability')
        expect(Ability.last.semantic_version).to eq('1.0.0')
      end
    end

    context 'when form is submitted with no data' do
      it 'shows validation errors and renders new template' do
        post organization_abilities_path(organization), params: {}

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:new)
        expect(response.body).to include('Form data is missing')
      end
    end

    context 'when form is submitted with missing ability parameter' do
      it 'shows validation errors and renders new template' do
        post organization_abilities_path(organization), params: {
          some_other_param: 'value'
        }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:new)
        expect(response.body).to include('Form data is missing')
      end
    end

    context 'when form is submitted with invalid data' do
      it 'shows validation errors and renders new template' do
        post organization_abilities_path(organization), params: {
          ability: {
            name: '', # Invalid: empty name
            description: 'Test Description',
            organization_id: organization.id,
            version_type: 'ready'
            # Missing milestone descriptions
          }
        }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:new)
        expect(response.body).to include('Name can&#39;t be blank')
        expect(response.body).to include('At least one milestone description is required')
      end

      it 'preserves form data when validation fails' do
        post organization_abilities_path(organization), params: {
          ability: {
            name: 'Test Ability',
            description: '', # Invalid: empty description
            organization_id: organization.id,
            version_type: 'ready',
            milestone_1_description: 'Basic understanding'
            # Missing other milestone descriptions
          }
        }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:new)
        
        # Form should preserve the submitted data
        expect(response.body).to include('value="Test Ability"')
        expect(response.body).to include('Basic understanding')
        expect(response.body).to include('Description can&#39;t be blank')
      end

      it 'shows specific field errors instead of generic ones' do
        post organization_abilities_path(organization), params: {
          ability: {
            name: '', # Invalid: empty name
            description: '', # Invalid: empty description
            organization_id: organization.id,
            version_type: 'ready'
            # Missing milestone descriptions
          }
        }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:new)
        
      # Should show specific field errors
        expect(response.body).to include('Name can&#39;t be blank')
      expect(response.body).to include('Description can&#39;t be blank')
      expect(response.body).to include('At least one milestone description is required')
      
      # Should NOT show generic "Form data is missing" error
      expect(response.body).not_to include('Form data is missing')
      end
    end

    context 'when form is submitted without version type' do
      it 'shows validation error for missing version type' do
        post organization_abilities_path(organization), params: {
          ability: {
            name: 'Test Ability',
            description: 'Test Description',
            organization_id: organization.id,
            milestone_1_description: 'Basic understanding'
            # Missing version_type
          }
        }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:new)
        expect(response.body).to include('Version type can&#39;t be blank')
      end
    end
  end

  describe 'PATCH /organizations/:organization_id/abilities/:id' do
    let(:ability) { create(:ability, company: organization, semantic_version: '1.0.0') }

    context 'when form is submitted with valid data' do
      it 'updates the ability successfully' do
        patch organization_ability_path(organization, ability), params: {
          ability: {
            name: 'Updated Ability',
            description: 'Updated Description',
            organization_id: organization.id,
            version_type: 'fundamental',
            milestone_1_description: 'Updated milestone 1',
            milestone_2_description: 'Updated milestone 2',
            milestone_3_description: 'Updated milestone 3',
            milestone_4_description: 'Updated milestone 4',
            milestone_5_description: 'Updated milestone 5'
          }
        }

        expect(response).to have_http_status(:redirect)
        ability.reload
        expect(response).to redirect_to(organization_ability_path(organization, ability))
        expect(ability.name).to eq('Updated Ability')
        expect(ability.semantic_version).to eq('2.0.0') # Major version bump
      end
    end

    context 'when form is submitted with no data' do
      it 'shows validation errors and renders edit template' do
        patch organization_ability_path(organization, ability), params: {}

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:edit)
        expect(response.body).to include('Form data is missing')
      end
    end
  end

  describe 'GET show' do
    let(:ability) { create(:ability, company: organization, name: 'Kudos Card Ability') }

    it 'renders Public Kudos card with observation index links' do
      get organization_ability_path(organization, ability)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Public Kudos')
      expect(response.body).to include('Show all Kudos for')
      expect(response.body).to include('rateable_type=Ability')
      expect(response.body).to include("rateable_id=#{ability.id}")
      expect(response.body).to include('view=wall')
    end

    it 'places linked Clarity docs above Public Kudos and offers the chooser' do
      document = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Ability Playbook")
      document.document_links.create!(linkable: ability)

      get organization_ability_path(organization, ability)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("abilityShowPageHelp")
      expect(response.body).to include("Clarity docs linked to #{ability.name}")
      expect(response.body).to include("Ability Playbook")
      expect(response.body).to include("Add Document")
      expect(response.body).to include(choose_clarity_document_organization_ability_path(organization, ability))
      expect(response.body.index("Clarity docs linked to #{ability.name}")).to be < response.body.index("Public Kudos")
    end

    it 'shows Ability + teammate lens button in Actions and omits Associated Goals on catalog show' do
      get organization_ability_path(organization, ability)
      lens_href = organization_teammate_ability_path(organization, teammate, ability)
      expect(response.body).to include(lens_href)
      expect(response.body).to include('ability-actions')
      expect(response.body).to include("#{ability.name} + #{person.casual_name}")
      expect(response.body).not_to include('Associated Goals')
    end

    it 'shows manage assignment milestones in the assignments-requiring card' do
      get organization_ability_path(organization, ability)
      expect(response.body).to include('assignments-requiring-this-ability')
      expect(response.body).to include(organization_ability_assignment_milestones_path(organization, ability))
      expect(response.body).to include('Manage assignment milestones')
    end

    it 'renders description and milestone definitions as markdown HTML' do
      ability.update!(
        description: '**Bold** intro.',
        milestone_2_description: 'Level two *emphasis*.'
      )
      get organization_ability_path(organization, ability)
      expect(response.body).to include('markdown-content')
      expect(response.body).to match(%r{<strong>Bold</strong>})
      expect(response.body).to match(%r{<em>emphasis</em>})
      expect(response.body).to include('Milestone 2 (Advanced)')
    end

    it 'shows spotlight audit footer with PaperTrail change history link' do
      get organization_ability_path(organization, ability)
      expect(response.body).to include('Created by ')
      expect(response.body).to include('Last updated by ')
      expect(response.body).to include('View full change history')
      expect(response.body).to include('/paper_trail')
      expect(response.body).to include('item_type=Ability')
      expect(response.body).to include("item_id=#{ability.id}")
      expect(response.body).to include("Who has viewed this")
      expect(response.body).to include("/view_history")
      expect(response.body).to include("item_type=Ability")
      expect(response.body).to include("item_id=#{ability.id}")
    end

    it 'renders three-band layout with uncarded essentials and empty first-rating alignment' do
      get organization_ability_path(organization, ability)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('abilityShowPageHelp')
      expect(response.body).to include("#{ability.name} - Connected")
      expect(response.body).to include("#{ability.name} continuously more clear")
      expect(response.body).to include('Milestone descriptions')
      expect(response.body).not_to include('id="ability-details"')
      expect(response.body).to include('Initial milestone rating alignment')
      expect(response.body).to include('No both-sided first ratings')
      expect(response.body).to include('anonymous markers')
      expect(response.body).to include('Proposed edits')
    end

    it 'renders anonymous dots for both-sided first ratings without names' do
      observed = create(:teammate, :unassigned_employee, organization: organization, person: create(:person, first_name: 'Secret', last_name: 'Person'))
      calibration = create(:ability_milestone_calibration, company_teammate: observed)
      create(
        :ability_milestone_calibration_item,
        ability_milestone_calibration: calibration,
        ability: ability,
        employee_first_rating: 2,
        manager_first_rating: 3
      )

      get organization_ability_path(organization, ability)

      expect(response.body).to include('talent-density-viz-dot')
      expect(response.body).to include('Anonymous calibration pair')
      expect(response.body).to include('Emp+mgr differed (no final yet)')
      expect(response.body).not_to include('Secret')
    end
  end

  describe 'archiving' do
    let(:ability) { create(:ability, company: organization) }

    describe 'GET archive' do
      it 'renders archive confirmation page' do
        get archive_organization_ability_path(organization, ability)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Archive Ability')
        expect(response.body).to include(ability.name)
      end
    end

    describe 'PATCH execute_archive' do
      it 'archives ability when archivable and redirects to show' do
        expect(ability.archivable?).to be true
        patch execute_archive_organization_ability_path(organization, ability)
        expect(response).to redirect_to(organization_ability_path(organization, ability))
        expect(ability.reload.archived?).to be true
      end

      it 'redirects back with alert when not archivable' do
        asg = create(:assignment, company: organization)
        create(:assignment_ability, assignment: asg, ability: ability, milestone_level: 1)
        expect(ability.reload.archivable?).to be false
        patch execute_archive_organization_ability_path(organization, ability)
        expect(response).to have_http_status(:redirect)
        expect(ability.reload.archived?).to be false
      end
    end

    describe 'PATCH restore' do
      before { ability.update_columns(deleted_at: 1.day.ago) }

      it 'restores ability and redirects to show' do
        patch restore_organization_ability_path(organization, ability)
        expect(response).to redirect_to(organization_ability_path(organization, ability))
        expect(ability.reload.archived?).to be false
      end
    end

    context 'when ability is archived' do
      before { ability.update_columns(deleted_at: 1.day.ago) }

      it 'show page displays archived banner' do
        get organization_ability_path(organization, ability)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Archived as of')
      end
    end
  end

  describe 'GET /organizations/:organization_id/abilities (index) tools row' do
    it 'shows Other Ability tools with Proposed Abilities, Award Milestone, and the abilities download' do
      get organization_abilities_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Other Ability tools:')
      expect(response.body).to include('Proposed Abilities')
      expect(response.body).to include('Award Milestone')
      expect(response.body).to include(new_organization_teammate_milestone_path(organization))
      expect(response.body).to include('Download abilities (CSV)')
      expect(response.body).not_to include('More actions')
    end
  end

  describe 'GET /organizations/:organization_id/abilities (index) with show_archived' do
    let!(:archived_ability) do
      create(:ability, company: organization, name: 'Archived Ability').tap { |a| a.update_columns(deleted_at: 1.day.ago) }
    end
    let!(:visible_ability) { create(:ability, company: organization, name: 'Visible Ability') }

    before do
      teammate
      sign_in_as_teammate_for_request(person, organization)
    end

    it 'excludes archived abilities by default' do
      get organization_abilities_path(organization)
      expect(response).to have_http_status(:success)
      expect(assigns(:abilities).to_a).not_to include(archived_ability)
      expect(assigns(:abilities).to_a).to include(visible_ability)
    end

    it 'includes archived abilities when show_archived=1' do
      get organization_abilities_path(organization, show_archived: '1')
      expect(response).to have_http_status(:success)
      list = assigns(:abilities).to_a
      expect(list).to include(archived_ability, visible_ability)
    end
  end

  describe 'GET /organizations/:organization_id/abilities' do
    let!(:ability_v1) { create(:ability, company: organization, semantic_version: '1.0.0', name: 'Ability v1') }
    let!(:ability_v1_2) { create(:ability, company: organization, semantic_version: '1.2.3', name: 'Ability v1.2') }
    let!(:ability_v2) { create(:ability, company: organization, semantic_version: '2.0.0', name: 'Ability v2') }
    let!(:ability_v0) { create(:ability, company: organization, semantic_version: '0.1.0', name: 'Ability v0') }

    before do
      teammate
      sign_in_as_teammate_for_request(person, organization)
    end

    it 'shows the standard spotlight footer with attainment and required-for chips' do
      get organization_abilities_path(organization)
      expect(response).to have_http_status(:success)
      expect(assigns(:current_spotlight)).to eq('none')
      expect(response.body).to include('Modify Filters')
      expect(response.body).to include('btn-group-xs')
      expect(response.body).to include('spotlight-footer-quick-filter')
      expect(response.body).to include('All abilities')
      expect(response.body).to include("Abilities I&#39;ve attained").or include("Abilities I've attained")
      expect(response.body).to include('Required for current position')
      expect(response.body).to include('Required for current and future position')
      expect(response.body).to include('ability-sort-direction')
      expect(response.body).to include('Sort:')
      expect(response.body).to include('spotlight-footer-popover')
      expect(response.body).to include('Quick View')
      expect(response.body).to include('abilities-quick-view-layout')
      expect(response.body).to include('Select an ability to preview it here.')
    end

    it 'renders nested department Quick View as the default with selected preview' do
      parent = create(:department, company: organization, name: 'Ability Parent')
      child = create(:department, company: organization, name: 'Ability Child', parent_department: parent)
      selected = create(:ability, company: organization, department: child, name: 'Quick View Ability',
                                  description: 'Spot patterns quickly.',
                                  milestone_1_description: 'Recognize the basics')
      create(:ability, company: organization, name: 'Unfiled Quick Ability')

      get organization_abilities_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('abilities-quick-view-layout')
      expect(response.body).to include('quick-view-folder')
      expect(response.body).to include('Ability Parent')
      expect(response.body).to include('Ability Child')
      expect(response.body).to include('No Department')
      expect(response.body).to include('(0/1)')
      expect(response.body).to include(quick_view_organization_ability_path(organization, selected))
      expect(response.body).not_to include('Spot patterns quickly.')

      get organization_abilities_path(organization, ability: selected.id)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Spot patterns quickly.')
      expect(response.body).to include('Recognize the basics')
      expect(response.body).to include('Open full page')
      expect(response.body).to include(organization_ability_path(organization, selected))
      expect(response.body).to include('is-selected')

      get quick_view_organization_ability_path(organization, selected),
          headers: { 'Turbo-Frame' => 'abilities_quick_view' }
      expect(response).to have_http_status(:success)
      expect(response.body).to include('abilities_quick_view')
      expect(response.body).to include('Quick View Ability')
      expect(response.body).to include('Open full page')

      get quick_view_organization_ability_path(organization, selected)
      expect(response).to redirect_to(organization_abilities_path(organization, view: 'quick_view', ability: selected.id))
    end

    it 'keeps table view available from customize view' do
      get customize_view_organization_abilities_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('view_quick_view')
      expect(response.body).to include('Quick View')

      patch update_view_organization_abilities_path(organization),
            params: { view: 'table', spotlight: 'none' }
      expect(response).to have_http_status(:redirect)
      expect(response.location).to include('view=table')
      expect(response.location).to include('spotlight=none')

      get organization_abilities_path(organization, view: 'table')
      expect(response).to have_http_status(:success)
      expect(response.body).not_to include('abilities-quick-view-layout')
      expect(response.body).to include('Ability v1')
    end

    it 'filters to abilities I have attained' do
      attained = create(:ability, company: organization, name: 'Attained Ability')
      other = create(:ability, company: organization, name: 'Not Attained Ability')
      create(:teammate_milestone, company_teammate: teammate, ability: attained, milestone_level: 1)

      get organization_abilities_path(organization, attained: 'me')
      expect(response).to have_http_status(:success)
      expect(response.body).to include(attained.name)
      expect(response.body).not_to include(other.name)
    end

    it 'filters by major version 1' do
      get organization_abilities_path(organization, major_version: 1)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Ability v1')
      expect(response.body).to include('Ability v1.2')
      expect(response.body).not_to include('Ability v2')
      expect(response.body).not_to include('Ability v0')
    end

    it 'filters by major version 2' do
      get organization_abilities_path(organization, major_version: 2)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Ability v2')
      expect(response.body).not_to include('Ability v1')
      expect(response.body).not_to include('Ability v1.2')
      expect(response.body).not_to include('Ability v0')
    end

    it 'filters by major version 0' do
      get organization_abilities_path(organization, major_version: 0)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Ability v0')
      expect(response.body).not_to include('Ability v1')
      expect(response.body).not_to include('Ability v1.2')
      expect(response.body).not_to include('Ability v2')
    end

    it 'shows all abilities when major_version is empty' do
      get organization_abilities_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Ability v1')
      expect(response.body).to include('Ability v1.2')
      expect(response.body).to include('Ability v2')
      expect(response.body).to include('Ability v0')
    end
  end

  describe 'GET /organizations/:organization_id/abilities (by-department spotlight)' do
    let!(:spotlight_department) { create(:department, company: organization, name: 'Engineering Spotlight') }
    let!(:department_linked_ability) { create(:ability, company: organization, department: spotlight_department) }

    before do
      teammate
      sign_in_as_teammate_for_request(person, organization)
    end

    it 'links each department name in the by-department spotlight to the department show page in a new tab' do
      get organization_abilities_path(organization, spotlight: 'by_department')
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
  end
end
