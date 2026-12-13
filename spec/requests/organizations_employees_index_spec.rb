require 'rails_helper'

RSpec.describe 'Organizations::Employees#index', type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:manager) { create(:person) }
  let(:direct_report) { create(:person) }
  
  before do
    # Create teammate with manage employment permission
    teammate = CompanyTeammate.create!(person: person, organization: organization, can_manage_employment: true)
    # Mock authentication
    allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(person)
    allow_any_instance_of(ApplicationController).to receive(:current_organization).and_return(organization)
    allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(teammate)
  end

  it 'renders without NoMethodError for unassigned employee uploads path' do
    expect {
      get organization_employees_path(organization)
    }.not_to raise_error
  end

  it 'renders the page successfully' do
    get organization_employees_path(organization)
    expect(response).to be_successful
  end

  it 'sets up all required instance variables' do
    get organization_employees_path(organization)
    expect(assigns(:organization)).to be_a(Organization)
    expect(assigns(:filtered_and_paginated_teammates)).to be_an(Array) # After pagination, teammates is an Array
    expect(assigns(:spotlight_stats)).to be_present
    expect(assigns(:current_filters)).to be_present
    expect(assigns(:current_sort)).to be_present
    expect(assigns(:current_direction)).to be_present
    expect(assigns(:current_view)).to be_present
    expect(assigns(:has_active_filters)).to be_present
  end

  it 'shows the standard spotlight footer without quick-filter chips' do
    get organization_employees_path(organization)
    expect(response).to be_successful
    expect(response.body).to include('Modify Filters')
    expect(response.body).to include('employee-sort-direction')
    expect(response.body).to include('Sort:')
    expect(response.body).to include('spotlight-footer-popover')
    expect(response.body).not_to include('spotlight-footer-quick-filter')
    expect(response.body).not_to include('btn-group-xs')
  end

  it 'keeps the spotlight footer when spotlight is none' do
    get organization_employees_path(organization, spotlight: 'none')
    expect(response).to be_successful
    expect(assigns(:current_spotlight)).to eq('none')
    expect(response.body).to include('Modify Filters')
    expect(response.body).to include('employee-sort-direction')
    expect(assigns(:spotlight_stats)).to eq({})
  end

  describe 'manager filter functionality' do
    let!(:manager_teammate) { CompanyTeammate.create!(person: manager, organization: organization) }
    let(:direct_report_teammate) { CompanyTeammate.create!(person: direct_report, organization: organization) }

    before do
      # Create employment tenure with manager relationship
      create(:employment_tenure, teammate: direct_report_teammate, company: organization, manager_teammate: manager_teammate, ended_at: nil)
      
      # Reload to ensure we have the CompanyTeammate instance
      manager_ct = CompanyTeammate.find(manager_teammate.id)
      
      # Mock authentication for manager
      allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(manager)
      allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(manager_ct)
    end

    it 'renders manager direct reports view successfully' do
      get organization_employees_path(organization, manager_teammate_id: manager_teammate.id, display: 'check_in_status')
      expect(response).to be_successful
    end

    it 'sets manager spotlight type when manager filter is active' do
      get organization_employees_path(organization, manager_teammate_id: manager_teammate.id, display: 'check_in_status')
      expect(assigns(:current_spotlight)).to eq('employee_health_overview')
    end

    it 'sets teammates spotlight type when no manager filter' do
      get organization_employees_path(organization)
      expect(assigns(:current_spotlight)).to eq('teammates_overview')
    end

    it 'includes manager_teammate_id in current_filters' do
      get organization_employees_path(organization, manager_teammate_id: manager_teammate.id)
      expect(assigns(:current_filters)[:manager_teammate_id]).to include(manager_teammate.id.to_s)
    end

    it 'includes multiple manager_teammate_ids in current_filters' do
      manager2 = create(:person)
      manager2_teammate = CompanyTeammate.create!(person: manager2, organization: organization, first_employed_at: 1.month.ago)
      direct_report2 = create(:person)
      direct_report2_teammate = create(:company_teammate, person: direct_report2, organization: organization, first_employed_at: 1.month.ago)
      create(:employment_tenure, teammate: direct_report2_teammate, company: organization, manager_teammate: manager2_teammate, ended_at: nil)
      
      get organization_employees_path(organization, manager_teammate_id: [manager_teammate.id, manager2_teammate.id])
      expect(assigns(:current_filters)[:manager_teammate_id]).to include(manager_teammate.id.to_s, manager2_teammate.id.to_s)
    end

    it 'handles check_in_status display view' do
      get organization_employees_path(organization, display: 'check_in_status')
      expect(assigns(:current_view)).to eq('check_in_status')
    end

    it 'eager loads check-in data when using check_in_status display' do
      # Ensure we have at least one direct report (update existing tenure instead of creating new one)
      direct_report_teammate.update!(first_employed_at: 1.month.ago)
      existing_tenure = EmploymentTenure.find_by(company_teammate: direct_report_teammate, company: organization)
      if existing_tenure
        existing_tenure.update!(manager_teammate: manager_teammate, started_at: 1.month.ago, ended_at: nil)
      else
        create(:employment_tenure, teammate: direct_report_teammate, company: organization, manager_teammate: manager_teammate, started_at: 1.month.ago, ended_at: nil)
      end
      
      get organization_employees_path(organization, manager_teammate_id: manager_teammate.id, display: 'check_in_status')
      
      # Should have eager loaded associations
      expect(assigns(:filtered_and_paginated_teammates)).to be_present
      # The teammates should be properly loaded with associations
    end

    it 'calculates manager-specific spotlight stats' do
      get organization_employees_path(
        organization,
        manager_teammate_id: manager_teammate.id,
        display: 'check_in_status',
        spotlight: 'manager_lite'
      )

      spotlight_stats = assigns(:spotlight_stats)
      expect(spotlight_stats).to include(:total_teammates)
      expect(spotlight_stats).to include(:teammates_with_position_check_in)
      expect(spotlight_stats).to include(:teammates_with_assignment_check_in)
      expect(spotlight_stats).to include(:teammates_with_aspiration_check_in)
      expect(spotlight_stats).to include(:teammates_with_active_goal)
    end

    it 'handles empty direct reports gracefully' do
      # Remove the direct report
      EmploymentTenure.where(manager_teammate: manager_teammate).destroy_all
      
      get organization_employees_path(organization, manager_teammate_id: manager_teammate.id, display: 'check_in_status')
      
      # Should return empty results since manager has no direct reports
      expect(response).to be_successful
      teammates = assigns(:filtered_and_paginated_teammates)
      expect(teammates).to be_empty
    end

    it 'maintains pagination with manager filter' do
      # Create many direct reports (need at least 26 for page 2 with 25 items per page)
      30.times do |i|
        person = create(:person, first_name: "Employee#{i}", last_name: "Test")
        teammate = create(:company_teammate, person: person, organization: organization, first_employed_at: 1.month.ago)
        create(:employment_tenure, teammate: teammate, company: organization, manager_teammate: manager_teammate, started_at: 1.month.ago, ended_at: nil)
      end
      
      get organization_employees_path(organization, manager_teammate_id: manager_teammate.id, page: 2)
      
      expect(response).to be_successful
      expect(assigns(:filtered_and_paginated_teammates)).to be_present
    end
  end

  describe 'authorization' do
    let(:non_manager) { create(:person) }
    let!(:non_manager_teammate) { create(:company_teammate, person: non_manager, organization: organization) }

    before do
      # Reload as CompanyTeammate to ensure has_direct_reports? method is available
      non_manager_ct = CompanyTeammate.find(non_manager_teammate.id)
      allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(non_manager)
      allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(non_manager_ct)
    end

    it 'allows non-manager to access manager filter view (shows empty if no direct reports)' do
      # Remove any direct reports for this non-manager (they shouldn't have any)
      EmploymentTenure.where(manager_teammate: non_manager_teammate).destroy_all
      
      get organization_employees_path(organization, manager_teammate_id: non_manager_teammate.id, display: 'check_in_status')
      
      expect(response).to be_successful
      teammates = assigns(:filtered_and_paginated_teammates)
      expect(teammates).to be_empty
    end

    it 'allows non-managers to access regular teammates view' do
      get organization_employees_path(organization)
      expect(response).to be_successful
    end
  end

  describe 'parameter handling' do
    let!(:manager_teammate) { CompanyTeammate.create!(person: manager, organization: organization) }

    it 'handles invalid manager_teammate_id values gracefully' do
      get organization_employees_path(organization, manager_teammate_id: 999999)
      expect(response).to be_successful
      expect(assigns(:current_filters)[:manager_teammate_id]).to include('999999')
    end

    it 'handles missing current_person with manager filter' do
      allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(nil)
      
      # Without a current_person, the manager filter should redirect (authentication likely kicks in)
      get organization_employees_path(organization, manager_teammate_id: manager_teammate.id)
      # Response will be redirected (either to employees path or root due to auth)
      expect(response).to be_redirect
    end

    it 'handles both view and display parameters' do
      get organization_employees_path(organization, view: 'cards', display: 'check_in_status')
      expect(assigns(:current_view)).to eq('check_in_status') # display should take precedence
    end

    it 'handles empty manager_teammate_id parameter' do
      get organization_employees_path(organization, manager_teammate_id: '')
      expect(response).to be_successful
      expect(assigns(:current_filters)[:manager_teammate_id]).to be_nil
    end

    it 'handles multiple manager_teammate_ids with empty values' do
      get organization_employees_path(organization, manager_teammate_id: ['', manager_teammate.id, ''])
      expect(response).to be_successful
      expect(assigns(:current_filters)[:manager_teammate_id]).to include(manager_teammate.id.to_s)
    end
  end

  describe 'integration with existing filters' do
    let(:manager_teammate) { CompanyTeammate.create!(person: manager, organization: organization) }
    let(:direct_report_teammate) { CompanyTeammate.create!(person: direct_report, organization: organization) }

    before do
      create(:employment_tenure, teammate: direct_report_teammate, company: organization, manager_teammate: manager_teammate, ended_at: nil)
      
      # Reload as CompanyTeammate to ensure has_direct_reports? method is available
      manager_ct = CompanyTeammate.find(manager_teammate.id)
      
      allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(manager)
      allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(manager_ct)
    end

    it 'combines manager filter with status filter' do
      # Make direct report an assigned employee
      direct_report_teammate.update!(first_employed_at: 1.month.ago)
      
      get organization_employees_path(organization, manager_teammate_id: manager_teammate.id, status: 'assigned_employee')
      
      expect(response).to be_successful
      expect(assigns(:current_filters)[:manager_teammate_id]).to include(manager_teammate.id.to_s)
      # Status is now an array after expansion
      expect(assigns(:current_filters)[:status]).to include('assigned_employee')
    end

    it 'combines manager filter with permission filter' do
      direct_report_teammate.update!(can_manage_employment: true)
      
      get organization_employees_path(organization, manager_teammate_id: manager_teammate.id, permission: 'employment_mgmt')
      
      expect(response).to be_successful
      expect(assigns(:current_filters)[:manager_teammate_id]).to include(manager_teammate.id.to_s)
      expect(assigns(:current_filters)[:permission]).to eq('employment_mgmt')
    end

    it 'combines manager filter with department filter' do
      department = create(:department, company: organization)
      
      get organization_employees_path(organization, manager_teammate_id: manager_teammate.id, department_id: department.id)
      
      expect(response).to be_successful
      expect(assigns(:current_filters)[:manager_teammate_id]).to include(manager_teammate.id.to_s)
      expect(assigns(:current_filters)[:department_id]).to include(department.id.to_s)
    end
  end

  describe 'status filtering' do
    let(:active_employee) { create(:person) }
    let(:unassigned_employee) { create(:person) }
    let(:terminated_employee) { create(:person) }
    let(:huddle_only_participant) { create(:person) }

    let!(:active_teammate) { create(:company_teammate, person: active_employee, organization: organization, first_employed_at: 1.month.ago) }
    let!(:unassigned_teammate) { create(:company_teammate, person: unassigned_employee, organization: organization, first_employed_at: 2.months.ago) }
    let!(:terminated_teammate) { create(:company_teammate, person: terminated_employee, organization: organization, first_employed_at: 6.months.ago, last_terminated_at: 1.month.ago) }
    let!(:huddle_only_teammate) { create(:company_teammate, person: huddle_only_participant, organization: organization, first_employed_at: nil, last_terminated_at: nil) }

    before do
      # Create employment tenure for active employee
      create(:employment_tenure, teammate: active_teammate, company: organization, started_at: 2.months.ago, ended_at: nil)
      # No employment tenure for unassigned (they have first_employed_at but no active tenure)
      # Create terminated employment tenure (started_at must be before ended_at)
      create(:employment_tenure, teammate: terminated_teammate, company: organization, started_at: 6.months.ago, ended_at: 1.month.ago)
      # Create huddle participation for huddle-only participant
      team = create(:team, company: organization)
      huddle = create(:huddle, team: team)
      create(:huddle_participant, teammate: huddle_only_teammate, huddle: huddle)
    end

    describe 'default active filter' do
      it 'defaults to active filter when status is not specified' do
        get organization_employees_path(organization)
        
        expect(response).to be_successful
        # Status should be expanded to granular statuses for checkbox display
        expect(assigns(:current_filters)[:status]).to include('assigned_employee', 'unassigned_employee')
        
        # Should only include active employees
        teammate_ids = assigns(:filtered_and_paginated_teammates).map(&:id)
        expect(teammate_ids).to include(active_teammate.id)
        expect(teammate_ids).to include(unassigned_teammate.id)
        expect(teammate_ids).not_to include(terminated_teammate.id)
        expect(teammate_ids).not_to include(huddle_only_teammate.id)
      end

      it 'allows user to explicitly remove default filter by setting status to all_employed' do
        get organization_employees_path(organization, status: 'all_employed')
        
        expect(response).to be_successful
        # Status should be expanded to granular statuses for checkbox display
        expect(assigns(:current_filters)[:status]).to include('assigned_employee', 'unassigned_employee', 'terminated')
        
        # Should include all ever-employed teammates
        teammate_ids = assigns(:filtered_and_paginated_teammates).map(&:id)
        expect(teammate_ids).to include(active_teammate.id)
        expect(teammate_ids).to include(unassigned_teammate.id)
        expect(teammate_ids).to include(terminated_teammate.id)
        expect(teammate_ids).not_to include(huddle_only_teammate.id)
      end
    end

    describe 'huddle-only participants exclusion' do
      it 'excludes huddle-only participants with default active filter' do
        get organization_employees_path(organization)
        
        expect(response).to be_successful
        teammate_ids = assigns(:filtered_and_paginated_teammates).map(&:id)
        expect(teammate_ids).not_to include(huddle_only_teammate.id)
      end

      it 'excludes huddle-only participants with all_employed filter' do
        get organization_employees_path(organization, status: 'all_employed')
        
        expect(response).to be_successful
        teammate_ids = assigns(:filtered_and_paginated_teammates).map(&:id)
        expect(teammate_ids).not_to include(huddle_only_teammate.id)
      end
    end

    describe 'uniqueness' do
      it 'returns unique teammates even when joins might create duplicates' do
        # Create a teammate with multiple employment tenures
        person_with_multiple_tenures = create(:person)
        teammate_with_tenures = create(:company_teammate, person: person_with_multiple_tenures, organization: organization, first_employed_at: 3.months.ago)
        
      # Create multiple employment tenures (started_at must be before ended_at)
      create(:employment_tenure, teammate: teammate_with_tenures, company: organization, started_at: 3.months.ago, ended_at: 2.months.ago)
      create(:employment_tenure, teammate: teammate_with_tenures, company: organization, started_at: 2.months.ago, ended_at: nil)

        get organization_employees_path(organization)
        
        expect(response).to be_successful
        teammate_ids = assigns(:filtered_and_paginated_teammates).map(&:id)
        # Should only appear once despite multiple tenures
        expect(teammate_ids.count { |id| id == teammate_with_tenures.id }).to eq(1)
      end
    end
  end

  describe 'vertical_hierarchy view' do
    let(:company_org) { create(:organization) }
    let(:employee_person) { create(:person) }
    let!(:employee_teammate) { CompanyTeammate.create!(person: employee_person, organization: company_org, first_employed_at: 1.month.ago) }
    let!(:employment_tenure) { create(:employment_tenure, teammate: employee_teammate, company: company_org, started_at: 1.month.ago, ended_at: nil) }

    before do
      allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(employee_person)
      allow_any_instance_of(ApplicationController).to receive(:current_organization).and_return(company_org)
      allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(employee_teammate)
    end

    it 'does not raise NoMethodError when accessing vertical_hierarchy view with organization filter' do
      expect {
        get organization_employees_path(company_org, view: 'vertical_hierarchy', organization_id: company_org.id)
      }.not_to raise_error
      expect(response).to be_successful
      expect(assigns(:hierarchy_tree)).to be_an(Array)
    end

    it 'does not raise NoMethodError when accessing vertical_hierarchy view with permission filter' do
      expect {
        get organization_employees_path(company_org, view: 'vertical_hierarchy', permission: ['employment_mgmt'])
      }.not_to raise_error
      expect(response).to be_successful
      expect(assigns(:hierarchy_tree)).to be_an(Array)
    end

    it 'does not raise NoMethodError when accessing vertical_hierarchy view with manager filter' do
      manager = create(:person)
      manager_teammate = CompanyTeammate.create!(person: manager, organization: company_org, first_employed_at: 1.month.ago)
      # Update existing employment tenure to have manager instead of creating a new one
      employment_tenure.update!(manager_teammate: manager_teammate)
      
      manager_ct = manager_teammate
      allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(manager)
      allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(manager_ct)

      expect {
        get organization_employees_path(company_org, view: 'vertical_hierarchy', manager_teammate_id: manager_teammate.id)
      }.not_to raise_error
      expect(response).to be_successful
      expect(assigns(:hierarchy_tree)).to be_an(Array)
    end

    it 'handles organization hierarchy without error' do
      # Create a company with a team
      company = create(:organization)
      team = create(:team, company: company)
      
      # Create a person with CompanyTeammate
      person = create(:person)
      company_teammate = CompanyTeammate.create!(person: person, organization: company, first_employed_at: 1.month.ago)
      
      # Create employment tenure for the company teammate
      create(:employment_tenure, teammate: company_teammate, company: company, started_at: 1.month.ago, ended_at: nil)
      
      allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(person)
      allow_any_instance_of(ApplicationController).to receive(:current_organization).and_return(company)
      allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(company_teammate)
      
      expect {
        get organization_employees_path(company, view: 'vertical_hierarchy')
      }.not_to raise_error
      expect(response).to be_successful
    end
  end

  describe 'department filter functionality' do
    let(:department) { create(:department, company: organization) }
    let(:department2) { create(:department, company: organization) }
    let(:employee1) { create(:person) }
    let(:employee2) { create(:person) }
    
    let!(:teammate1) { create(:company_teammate, person: employee1, organization: organization, first_employed_at: 1.month.ago) }
    let!(:teammate2) { create(:company_teammate, person: employee2, organization: organization, first_employed_at: 1.month.ago) }

    before do
      create(:employment_tenure, teammate: teammate1, company: organization, started_at: 1.month.ago, ended_at: nil)
      create(:employment_tenure, teammate: teammate2, company: organization, started_at: 1.month.ago, ended_at: nil)
    end

    # Note: Department filtering through EmploymentTenure.department has been deprecated
    # Departments are now a separate model. These tests verify the page loads with department_id params.
    
    it 'handles department_id param without error' do
      get organization_employees_path(organization, department_id: department.id)
      expect(response).to be_successful
    end

    it 'handles multiple department_ids without error' do
      get organization_employees_path(organization, department_id: [department.id, department2.id])
      expect(response).to be_successful
    end

    it 'includes department_id in current_filters when provided' do
      get organization_employees_path(organization, department_id: department.id)
      expect(assigns(:current_filters)[:department_id]).to include(department.id.to_s)
    end

    it 'combines department filter with manager filter params' do
      manager = create(:person)
      manager_teammate = CompanyTeammate.create!(person: manager, organization: organization, first_employed_at: 1.month.ago)
      
      get organization_employees_path(organization, department_id: department.id, manager_teammate_id: manager_teammate.id)
      
      expect(response).to be_successful
      expect(assigns(:current_filters)[:department_id]).to include(department.id.to_s)
      expect(assigns(:current_filters)[:manager_teammate_id]).to include(manager_teammate.id.to_s)
    end
  end

  describe 'start_page view and actions' do
    let(:viewer_person) { create(:person) }
    let!(:viewer_teammate) { create(:company_teammate, person: viewer_person, organization: organization, first_employed_at: 1.year.ago) }
    let(:other_person) { create(:person) }
    let!(:other_teammate) { create(:company_teammate, person: other_person, organization: organization, first_employed_at: 1.year.ago) }
    let(:report_person) { create(:person) }
    let!(:report_teammate) { create(:company_teammate, person: report_person, organization: organization, first_employed_at: 1.year.ago) }

    before do
      allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(viewer_person)
      allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(viewer_teammate)
      create(:employment_tenure, teammate: viewer_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
      create(:employment_tenure, teammate: report_teammate, company: organization, manager_teammate: viewer_teammate, started_at: 6.months.ago, ended_at: nil)
      create(:employment_tenure, teammate: other_teammate, company: organization, started_at: 6.months.ago, ended_at: nil)
      UserPreference.for_person(report_person).update_preference(StartHereDashboardService::PREFERENCE_KEY, {
        "about_me" => { "position" => 1 }
      })
    end

    it 'renders start_page display with summary and action' do
      get organization_employees_path(organization, view: 'start_page')

      expect(response).to be_successful
      expect(response.body).to include('Start Here Configuration')
      expect(response.body).to include('I want to use that')
    end

    it 'does not show copy button when teammate has no start here configuration' do
      get organization_employees_path(organization, view: 'start_page')
      doc = Nokogiri::HTML(response.body)
      path = copy_start_page_configuration_organization_employee_path(organization, other_teammate)
      button_form = doc.at_css("form[action='#{path}']")

      expect(button_form).to be_nil
    end

    it 'disables home page selector for unrelated teammate' do
      get organization_employees_path(organization, view: 'start_page')
      doc = Nokogiri::HTML(response.body)
      path = update_start_page_organization_employee_path(organization, other_teammate)
      select = doc.at_css("form[action='#{path}'] select[name='start_page']")

      expect(select).to be_present
      expect(select['disabled']).to eq('disabled')
    end

    it 'enables home page selector for self and managerial-hierarchy teammate' do
      get organization_employees_path(organization, view: 'start_page')
      doc = Nokogiri::HTML(response.body)
      self_path = update_start_page_organization_employee_path(organization, viewer_teammate)
      report_path = update_start_page_organization_employee_path(organization, report_teammate)

      self_select = doc.at_css("form[action='#{self_path}'] select[name='start_page']")
      report_select = doc.at_css("form[action='#{report_path}'] select[name='start_page']")

      expect(self_select).to be_present
      expect(self_select['disabled']).to be_nil
      expect(report_select).to be_present
      expect(report_select['disabled']).to be_nil
    end

    it 'updates start page when viewer is in managerial hierarchy' do
      patch update_start_page_organization_employee_path(organization, report_teammate), params: { start_page: 'insights' }
      key = "start_page_#{organization.id}"
      stored = UserPreference.for_person(report_person).preference(key)

      expect(response).to redirect_to(organization_employees_path(organization, view: 'start_page'))
      expect(stored).to eq('insights')
    end

    it 'rejects start page update for unauthorized teammate' do
      patch update_start_page_organization_employee_path(organization, other_teammate), params: { start_page: 'insights' }
      key = "start_page_#{organization.id}"
      stored = UserPreference.for_person(other_person).preference(key)

      expect(response).to redirect_to(organization_employees_path(organization))
      expect(stored).not_to eq('insights')
    end

    it 'copies only start here dashboard configuration to viewer' do
      source_prefs = UserPreference.for_person(other_person)
      source_prefs.update_preference(StartHereDashboardService::PREFERENCE_KEY, {
        "about_me" => { "position" => 1 },
        "my_goals" => { "position" => 2 }
      })
      source_prefs.update_preference("start_page_#{organization.id}", "insights")

      viewer_prefs = UserPreference.for_person(viewer_person)
      viewer_prefs.update_preference("start_page_#{organization.id}", "about_me")

      post copy_start_page_configuration_organization_employee_path(organization, other_teammate)

      copied = UserPreference.for_person(viewer_person).preferences[StartHereDashboardService::PREFERENCE_KEY]
      viewer_start_page = UserPreference.for_person(viewer_person).preference("start_page_#{organization.id}")

      expect(response).to redirect_to(organization_employees_path(organization, view: 'start_page'))
      expect(copied).to eq({
        "about_me" => { "position" => 1 },
        "my_goals" => { "position" => 2 }
      })
      expect(viewer_start_page).to eq("about_me")
    end
  end

end
