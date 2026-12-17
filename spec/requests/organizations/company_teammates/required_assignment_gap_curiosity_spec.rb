# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Required Assignment gap curiosity", type: :request do
  let(:organization) { create(:organization) }
  let(:manager) { create(:person) }
  let(:employee) { create(:person) }
  let!(:manager_teammate) do
    CompanyTeammate.find(create(:company_teammate, person: manager, organization: organization, can_manage_employment: true).id)
  end
  let!(:employee_teammate) { CompanyTeammate.find(create(:company_teammate, person: employee, organization: organization).id) }
  let!(:employment_tenure) do
    create(:employment_tenure,
      teammate: employee_teammate,
      company: organization,
      started_at: 1.month.ago,
      manager_teammate: manager_teammate)
  end
  let!(:required_assignment) { create(:assignment, company: organization, title: "Backend Development") }
  let!(:optional_assignment) { create(:assignment, company: organization, title: "Side Project") }

  before do
    create(:employment_tenure, teammate: manager_teammate, company: organization, started_at: 1.year.ago)
    manager_teammate.update!(first_employed_at: 1.year.ago)
    employee_teammate.update!(first_employed_at: 1.month.ago)
    create(:position_assignment, position: employment_tenure.position, assignment: required_assignment, assignment_type: "required")
    create(:assignment_tenure,
      teammate: employee_teammate,
      assignment: required_assignment,
      started_at: 1.month.ago,
      anticipated_energy_percentage: 40)
    sign_in_as_teammate_for_request(manager, organization)
  end

  describe "PATCH update_assignment_tenure_check_in_bypass" do
    it "saves Day-to-Day first, then asks about a newly missing required Assignment" do
      patch update_assignment_tenure_check_in_bypass_organization_company_teammate_path(organization, employee_teammate),
            params: { assignment_tenures: { required_assignment.id.to_s => "0" } }

      expect(AssignmentTenure.find_by(company_teammate: employee_teammate, assignment: required_assignment).ended_at).to eq(Date.current)
      expect(response).to redirect_to(required_assignment_gap_curiosity_organization_company_teammate_path(organization, employee_teammate))
      follow_redirect!
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Day-to-Day Assignments for #{employee_teammate.person.casual_name} are saved")
      expect(response.body).to include("Is the Position changing too?")
      expect(response.body).to include("Backend Development")
      expect(response.body).to include("requiredAssignmentGapCuriosityPageHelp")
      expect(response.body).to include("Known for now")
    end

    it "asks when a Day-to-Day save leaves an already-missing required Assignment uncovered" do
      AssignmentTenure.find_by(company_teammate: employee_teammate, assignment: required_assignment).update!(ended_at: Date.current, anticipated_energy_percentage: 0)

      patch update_assignment_tenure_check_in_bypass_organization_company_teammate_path(organization, employee_teammate),
            params: { assignment_tenures: { optional_assignment.id.to_s => "15" } }

      expect(response).to redirect_to(required_assignment_gap_curiosity_organization_company_teammate_path(organization, employee_teammate))
    end

    it "skips the question while known-for-now is still before the revisit date" do
      AssignmentTenure.find_by(company_teammate: employee_teammate, assignment: required_assignment).update!(ended_at: Date.current, anticipated_energy_percentage: 0)
      create(:required_assignment_known_for_now,
        teammate: employee_teammate,
        position: employment_tenure.position,
        assignment: required_assignment,
        revisit_on: Date.current + 10.days)

      patch update_assignment_tenure_check_in_bypass_organization_company_teammate_path(organization, employee_teammate),
            params: { assignment_tenures: { optional_assignment.id.to_s => "15" } }

      expect(response).to redirect_to(complete_picture_organization_company_teammate_path(organization, employee_teammate))
    end
  end

  describe "GET required_assignment_gap_curiosity" do
    before do
      AssignmentTenure.find_by(company_teammate: employee_teammate, assignment: required_assignment).update!(ended_at: Date.current, anticipated_energy_percentage: 0)
    end

    it "renders the saved-first question page" do
      get required_assignment_gap_curiosity_organization_company_teammate_path(organization, employee_teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Keep required Assignments aligned")
      expect(response.body).to include("requiredAssignmentGapCuriosityPageHelp")
      expect(response.body).to include("Ask a MAAP manager to change the Position")
      expect(response.body).to include("revisit_on")
      expect(response.body).to include(%(<span class="mx-3 text-muted">OR</span>))
      expect(response.body).not_to include("people with")
    end

    it "offers Manage Assignments when the saver can edit the Position" do
      manager_teammate.update!(can_manage_maap: true)

      get required_assignment_gap_curiosity_organization_company_teammate_path(organization, employee_teammate)

      expect(response.body).to include("Edit #{employment_tenure.position.display_name} Assignments now")
      expect(response.body).to include("Change the Position later")
      expect(response.body).to include("return_to=")
      expect(response.body).to include(%(<span class="mx-3 text-muted">OR</span>))
      expect(response.body).not_to include("people with")
    end

    it "names other Title holders when more than one teammate has the Title" do
      title = employment_tenure.position.title
      sibling_level = create(:position_level, position_major_level: title.position_major_level)
      sibling_position = create(:position, title: title, position_level: sibling_level)
      other_person = create(:person)
      other_teammate = CompanyTeammate.find(create(:company_teammate, person: other_person, organization: organization).id)
      other_teammate.update!(first_employed_at: 1.month.ago)
      create(:employment_tenure, teammate: other_teammate, company: organization, started_at: 1.month.ago).update!(position: sibling_position)

      get required_assignment_gap_curiosity_organization_company_teammate_path(organization, employee_teammate)

      expect(response.body).to include("Editing this Position changes required Assignments for everyone currently on")
      expect(response.body).to include(employment_tenure.position.display_name)
      expect(response.body).to include("2 people with")
      expect(response.body).to include(title.display_name)
      expect(response.body).to include(organization_title_path(organization, title))
    end

    it "shows the Title-wide Position copy on the Manage Assignments path too" do
      manager_teammate.update!(can_manage_maap: true)
      title = employment_tenure.position.title
      other_person = create(:person)
      other_teammate = CompanyTeammate.find(create(:company_teammate, person: other_person, organization: organization).id)
      other_teammate.update!(first_employed_at: 1.month.ago)
      create(:employment_tenure, teammate: other_teammate, company: organization, started_at: 1.month.ago).update!(position: employment_tenure.position)

      get required_assignment_gap_curiosity_organization_company_teammate_path(organization, employee_teammate)

      expect(response.body).to include("Edit #{employment_tenure.position.display_name} Assignments now")
      expect(response.body).to include("2 people with")
      expect(response.body).to include(organization_title_path(organization, title))
    end
  end


  describe "PATCH resolve_required_assignment_gap_curiosity" do
    before do
      AssignmentTenure.find_by(company_teammate: employee_teammate, assignment: required_assignment).update!(ended_at: Date.current, anticipated_energy_percentage: 0)
    end

    it "records known-for-now with the chosen revisit date" do
      revisit_on = Date.current + 30.days

      expect {
        patch resolve_required_assignment_gap_curiosity_organization_company_teammate_path(organization, employee_teammate),
              params: { curiosity_choice: "known_for_now", revisit_on: revisit_on.to_s }
      }.to change(RequiredAssignmentKnownForNow, :count).by(1)

      record = RequiredAssignmentKnownForNow.last
      expect(record.teammate).to eq(employee_teammate)
      expect(record.position).to eq(employment_tenure.position)
      expect(record.assignment).to eq(required_assignment)
      expect(record.revisit_on).to eq(revisit_on)
      expect(response).to redirect_to(complete_picture_organization_company_teammate_path(organization, employee_teammate))
    end

    it "leaves the gap dirty when the Position will change later" do
      expect {
        patch resolve_required_assignment_gap_curiosity_organization_company_teammate_path(organization, employee_teammate),
              params: { curiosity_choice: "later" }
      }.not_to change(RequiredAssignmentKnownForNow, :count)

      expect(response).to redirect_to(complete_picture_organization_company_teammate_path(organization, employee_teammate))
    end
  end

  describe "GET assignment_tenure_check_in_bypass" do
    it "shows the known-for-now revisit date on a missing required Assignment" do
      AssignmentTenure.find_by(company_teammate: employee_teammate, assignment: required_assignment).update!(ended_at: Date.current, anticipated_energy_percentage: 0)
      create(:required_assignment_known_for_now,
        teammate: employee_teammate,
        position: employment_tenure.position,
        assignment: required_assignment,
        revisit_on: Date.current + 12.days)

      get assignment_tenure_check_in_bypass_organization_company_teammate_path(organization, employee_teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Known for now until")
      expect(response.body).to include("setDayToDayAssignmentsPageHelp")
    end
  end
end
