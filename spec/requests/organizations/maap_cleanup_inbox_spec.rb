# frozen_string_literal: true

require "rails_helper"

RSpec.describe "MAAP Cleanup Inbox", type: :request do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, :assigned_employee, person: person, organization: organization) }

  before do
    teammate
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET /organizations/:organization_id/maap_cleanup_inbox" do
    it "renders the beta inbox with seat ↔ position section" do
      get organization_maap_cleanup_inbox_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("MAAP Cleanup Inbox")
      expect(response.body).to include("Inboxes")
      expect(response.body).to include("Beta")
      expect(response.body).to include("Seat ↔ Position Alignment")
      expect(response.body).to include("Submitted MAAP proposals")
      expect(response.body).to include("Required Assignments")
      expect(response.body).to include("Teammates whose current Position requires Assignments they do not hold")
      expect(response.body).to include("Active tenures where seat titles do not include the position title")
      expect(response.body).to include("Show")
      expect(response.body).to include("maapCleanupInboxPageHelp")
    end

    it "expands the mismatched subtype and shows thin Change Seat / Add Positions actions" do
      other_title = create(:title, company: organization)
      seat = create(:seat, title: other_title, seat_needed_by: Date.current + 2.months)
      tenure = create(
        :employment_tenure,
        company: organization,
        company_teammate: teammate,
        seat: seat,
        ended_at: nil
      )

      get organization_maap_cleanup_inbox_path(organization, expand: ["mismatched_seat_position"])

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Hide")
      expect(response.body).to include(person.display_name)
      expect(CGI.unescapeHTML(response.body)).to include("Change #{person.casual_name}'s Seat")
      expect(response.body).to include("Add Positions to #{seat.display_name}")
      expect(response.body).to include(
        edit_organization_company_teammate_employment_tenure_path(organization, teammate, tenure)
      )
      expect(response.body).to include("Add Positions to #{seat.display_name}")
      expect(response.body).to include("You need MAAP manage permission to edit seat titles.")
      expect(response.body).to include("btn-link")
      expect(response.body).to include("link-primary")
      expect(response.body).to include("text-decoration-underline")
      expect(response.body).to include("bi-box-arrow-up-right")
    end

    it "is reached from the Inboxes landing in default navigation" do
      get organization_start_here_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization_inboxes_path(organization))
      expect(response.body).to include("Inboxes")
    end

    it "enables seat title actions for a MAAP manager" do
      teammate.update!(can_manage_maap: true)
      other_title = create(:title, company: organization)
      seat = create(:seat, title: other_title, seat_needed_by: Date.current + 2.months)
      create(
        :employment_tenure,
        company: organization,
        company_teammate: teammate,
        seat: seat,
        ended_at: nil
      )

      get organization_maap_cleanup_inbox_path(organization, expand: ["mismatched_seat_position"])

      expect(response).to have_http_status(:success)
      expect(response.body).to include(manage_titles_organization_seat_path(organization, seat))
    end

    it "shows a manager the report's missing required Assignment row and inbox actions" do
      teammate.update!(can_manage_employment: true)
      report_person = create(:person)
      report = create(:teammate, :assigned_employee, person: report_person, organization: organization)
      tenure = create(
        :employment_tenure,
        company: organization,
        company_teammate: report,
        started_at: 1.month.ago,
        manager_teammate: teammate
      )
      assignment = create(:assignment, company: organization, title: "Backend Development")
      create(:position_assignment, position: tenure.position, assignment: assignment, assignment_type: "required")

      get organization_maap_cleanup_inbox_path(organization, expand: ["missing_required_assignments"])

      expect(response).to have_http_status(:success)
      expect(response.body).to include(report_person.display_name)
      expect(response.body).to include("Backend Development")
      expect(response.body).to include("Uncovered 1")
      expect(response.body).to include("Known for now 0")
      expect(CGI.unescapeHTML(response.body)).to include("Set #{report_person.casual_name}'s Day-to-Day Assignments")
      expect(response.body).to include("Keep required Assignments aligned")
      expect(response.body).to include("You need MAAP manage permission to edit Position Assignments.")
      expect(response.body).to include("Known for now")
    end

    it "marks missing required Assignments known-for-now from the inbox" do
      teammate.update!(can_manage_employment: true)
      report = create(:teammate, :assigned_employee, organization: organization)
      tenure = create(
        :employment_tenure,
        company: organization,
        company_teammate: report,
        started_at: 1.month.ago,
        manager_teammate: teammate
      )
      assignment = create(:assignment, company: organization, title: "Backend Development")
      create(:position_assignment, position: tenure.position, assignment: assignment, assignment_type: "required")
      revisit_on = Date.current + 21.days

      expect {
        patch acknowledge_required_assignments_organization_maap_cleanup_inbox_path(organization),
              params: { teammate_id: report.id, revisit_on: revisit_on.to_s, expand: ["missing_required_assignments"] }
      }.to change(RequiredAssignmentKnownForNow, :count).by(1)

      record = RequiredAssignmentKnownForNow.last
      expect(record.teammate).to eq(report)
      expect(record.assignment).to eq(assignment)
      expect(record.revisit_on).to eq(revisit_on)
      expect(response).to redirect_to(organization_maap_cleanup_inbox_path(organization, expand: ["missing_required_assignments"]))
      follow_redirect!
      expect(response.body).to include("known for now until #{revisit_on.strftime('%B %d, %Y')}")
      expect(response.body).to include("Known for now 1")
    end

    it "does not let a teammate mark known-for-now for someone they cannot set Day-to-Day for" do
      report = create(:teammate, :assigned_employee, organization: organization)
      tenure = create(
        :employment_tenure,
        company: organization,
        company_teammate: report,
        started_at: 1.month.ago
      )
      assignment = create(:assignment, company: organization, title: "Backend Development")
      create(:position_assignment, position: tenure.position, assignment: assignment, assignment_type: "required")

      expect {
        patch acknowledge_required_assignments_organization_maap_cleanup_inbox_path(organization),
              params: { teammate_id: report.id, revisit_on: (Date.current + 10.days).to_s }
      }.not_to change(RequiredAssignmentKnownForNow, :count)

      expect(response).to redirect_to(organization_maap_cleanup_inbox_path(organization, expand: ["missing_required_assignments"]))
    end
  end
end
