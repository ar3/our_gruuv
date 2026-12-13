# frozen_string_literal: true

require "rails_helper"
require "nokogiri"

RSpec.describe "Organizations::Teammates::Assignments (1-by-1 check-in page)", type: :request do
  let(:organization) { create(:organization) }
  let(:employee_person) { create(:person) }
  let!(:employee_teammate) { create(:company_teammate, person: employee_person, organization: organization) }
  let(:assignment) { create(:assignment, company: organization, title: "Key Outcome Alpha") }
  let!(:assignment_tenure) do
    create(:assignment_tenure, teammate: employee_teammate, assignment: assignment, anticipated_energy_percentage: 35)
  end

  before do
    create(:employment_tenure, teammate: employee_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    employee_teammate.update!(first_employed_at: 1.year.ago) if employee_teammate.respond_to?(:first_employed_at)
  end

  def assignment_show_path(**options)
    organization_teammate_assignment_path(organization, employee_teammate, assignment, **options)
  end

  describe "GET show" do
    context "when the employee has no open check-in" do
      before { sign_in_as_teammate_for_request(employee_person, organization) }

      it "groups expected outcomes by type" do
        create(:assignment_outcome, assignment: assignment, outcome_type: "quantitative", description: "Item 10 ships")
        create(:assignment_outcome, assignment: assignment, outcome_type: "quantitative", description: "Item 2 ships")
        create(:assignment_outcome, :sentiment, assignment: assignment, description: "Team agrees: we are clear")

        get assignment_show_path

        expect(response).to have_http_status(:success)
        expect(response.body).to include("Expected Outcomes")
        expect(response.body).to include("Quantitative Outcomes")
        expect(response.body).to include("Sentiment Outcomes")
        expect(response.body).not_to include("Required Activities/Outputs")
        expect(response.body.index("Item 2 ships")).to be < response.body.index("Item 10 ships")
      end

      it "shows linked Playbook/Handbook Clarity docs and demotes the handbook blob" do
        assignment.update!(handbook: "LegacyTeammateHandbookBlob")
        create(
          :document,
          :with_text_block,
          :linked_to_assignment,
          organization: organization,
          owner: employee_teammate,
          assignment: assignment,
          kind: "playbook",
          title: "1:1 Desk Playbook",
          body: "Prefer this teammate handbook doc."
        )

        get assignment_show_path

        expect(response).to have_http_status(:success)
        expect(response.body).to include("1:1 Desk Playbook")
        expect(response.body).to include("Prefer this teammate handbook doc.")
        expect(response.body).not_to include("LegacyTeammateHandbookBlob")
      end

      it "still shows assignment energy allocation bars and page help" do
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include('data-controller="assignment-energy-allocation"')
        expect(response.body).to include("Planned Assignment-energy split")
        expect(response.body).to include("See and edit all assignments on bulk check-in")
        expect(response.body).to include("No open check-in")
        expect(response.body).not_to include('data-controller="check-in-autosave"')
      end
    end

    context "when a manager views the employee assignment page" do
      let(:manager_person) { create(:person) }
      let!(:manager_teammate) do
        create(:company_teammate, person: manager_person, organization: organization, can_manage_employment: true)
      end

      before do
        create(:employment_tenure,
          teammate: manager_teammate,
          company: organization,
          started_at: 1.year.ago,
          ended_at: nil)
        EmploymentTenure.find_by!(company_teammate: employee_teammate, company: organization).update!(manager_teammate: manager_teammate)
        create(:assignment_check_in,
          teammate: employee_teammate,
          assignment: assignment,
          check_in_started_on: Date.new(2026, 3, 15),
          employee_completed_at: nil,
          manager_completed_at: nil)
        sign_in_as_teammate_for_request(manager_person, organization)
      end

      it "does not show assignment energy allocation bars" do
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).not_to include('data-controller="assignment-energy-allocation"')
        expect(response.body).not_to include("See and edit all assignments on bulk check-in")
      end
    end

    context "when there is an open check-in" do
      before do
        create(:assignment_check_in,
          teammate: employee_teammate,
          assignment: assignment,
          check_in_started_on: Date.new(2026, 3, 15),
          employee_completed_at: nil,
          manager_completed_at: nil,
          manager_rating: nil,
          manager_private_notes: nil)
        sign_in_as_teammate_for_request(employee_person, organization)
      end

      it "accepts teammate_id me (and legacy my) for the signed-in teammate" do
        get organization_teammate_assignment_path(organization, "me", assignment)
        expect(response).to have_http_status(:success)

        get organization_teammate_assignment_path(organization, "my", assignment)
        expect(response).to have_http_status(:success)
      end

      it "shows the perspective context with assignment title" do
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include('data-controller="check-in-autosave"')
        expect(response.body).to match(/check-in-autosave#markDirty/)
        expect(response.body).to include('data-check-in-autosave-target="status"')
        expect(response.body).to include("This is your perspective on #{employee_person.casual_name} and #{assignment.title}")
        expect(response.body).to include("March 15, 2026")
        expect(response.body).to include("Your check-in on #{employee_person.casual_name} and #{assignment.title} is currently:")
        expect(response.body).to include("draft")
      end

      it "renders Consult OG period brief in the perspective callout above the form" do
        get assignment_show_path
        expect(response).to have_http_status(:success)
        summarize_label = "Consult OG to summarize #{employee_person.casual_name} and Assignment #{assignment.title} for this period"
        expect(response.body).to include(summarize_label)
        expect(response.body).to include('data-controller="check-in-period-brief-consult"')
        expect(response.body).to include("Use Copy or Append to Notes")
        expect(response.body).to include("Refresh/Update Brief")
        expect(response.body).to include("Append to notes")
        expect(response.body).to include("Copy brief")
        expect(response.body).to include('role="group"')
        expect(response.body).to include("view only")
        expect(response.body).to include("pOGOs")
        expect(response.body).not_to include(">Run consultation<")
        perspective_idx = response.body.index("check-in-perspective-notes")
        brief_idx = response.body.index(summarize_label)
        form_idx = response.body.index('data-controller="check-in-autosave"')
        expect(perspective_idx).to be < brief_idx
        expect(brief_idx).to be < form_idx
      end

      it "shows assignment energy allocation bars and bulk check-in link for the employee" do
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include('data-controller="assignment-energy-allocation"')
        expect(response.body).to include("data-assignment-energy-allocation-reflection-by-assignment-value")
        expect(response.body).to include("Planned Assignment-energy split")
        expect(response.body).to include("How you actually spent your energy")
        expect(response.body).to include("See and edit all assignments on bulk check-in")
        expect(response.body).to include(organization_company_teammate_check_ins_path(organization, employee_teammate))
        expect(response.body).to include("data-assignment-id=\"#{assignment.id}\"")
        expect(response.body).to include("data-assignment-energy-row")
        expect(response.body).to include('assignmentSingleItemCheckInPageHelp')
        expect(response.body).to include('What is MAAP?')
        expect(response.body).to include('Reflect Apart')
        expect(response.body).to include('Bulk vs 1-by-1')
      end

      it "shows the object queue and teammate modality switchers instead of the item dropdown" do
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include("Check-in Todos")
        expect(response.body).to include("your turn")
        expect(response.body).to include("View Full List")
        expect(response.body).to include("Bulk Check-In")
        expect(response.body).to include("Currently viewing")
        expect(response.body).not_to include("Checking-in on")
        expect(response.body).to include("1-by-1 clarity check-in")
        expect(response.body).to include("Switch teammate view")
      end

      it "shows an enabled force-close link when there is no active tenure and other side is empty" do
        assignment_tenure.update!(ended_at: Date.current)
        get assignment_show_path
        expect(response.body).to include("... OR...")
        expect(response.body).to include("[Force close this unnecessary check-in]")
        expect(response.body).not_to include("Active assignments can't force close check-ins")
        expect(response.body).to include(force_close_open_check_in_organization_teammate_assignment_path(organization, employee_teammate, assignment))
      end
    end

    context "when there is an open check-in and an active assignment tenure" do
      before do
        create(:assignment_check_in,
          teammate: employee_teammate,
          assignment: assignment,
          check_in_started_on: Date.new(2026, 3, 15),
          employee_completed_at: nil,
          manager_completed_at: nil,
          manager_rating: nil,
          manager_private_notes: nil)
        sign_in_as_teammate_for_request(employee_person, organization)
      end

      it "shows disabled force close with active-assignment tooltip" do
        get assignment_show_path
        expect(response.body).to include("[Force close this unnecessary check-in]")
        expect(response.body).to include("Active assignments can&#39;t force close check-ins")
        expect(response.body).not_to include(force_close_open_check_in_organization_teammate_assignment_path(organization, employee_teammate, assignment))
      end
    end

    context "when All Check-ins includes finalized acknowledgement statuses" do
      let!(:older_finalized) do
        create(:assignment_check_in, :finalized,
               teammate: employee_teammate,
               assignment: assignment,
               official_check_in_completed_at: 20.days.ago,
               employee_acknowledged_at: nil)
      end
      let!(:latest_finalized) do
        create(:assignment_check_in, :finalized,
               teammate: employee_teammate,
               assignment: assignment,
               official_check_in_completed_at: 2.days.ago,
               employee_acknowledged_at: nil)
      end

      before { sign_in_as_teammate_for_request(employee_person, organization) }

      it "links Waiting to be acknowledged for the latest and marks older ones Skipped" do
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include("All Check-ins")
        expect(response.body).to include("Skipped Employee Acknowledgement")
        expect(response.body).to include("Waiting to be acknowledged")
        expect(response.body).to include(
          acknowledge_organization_company_teammate_check_ins_path(organization, employee_teammate)
        )
      end

      it "links Acknowledged to Insights Acknowledgements when the latest is acknowledged" do
        latest_finalized.update!(employee_acknowledged_at: 1.day.ago)
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include("✅ Acknowledged")
        expect(response.body).to include(
          ERB::Util.html_escape(
            organization_insights_acknowledgements_path(
              organization,
              teammate_filter: "teammate_#{employee_teammate.id}",
              timeframe: "all_time"
            )
          )
        )
      end
    end

    context "when there is an open check-in and the assignment is required on the teammate's position" do
      let(:position_major_level) { create(:position_major_level) }
      let(:req_title) { create(:title, company: organization, position_major_level: position_major_level) }
      let(:position_level) { create(:position_level, position_major_level: position_major_level) }
      let(:req_position) { create(:position, title: req_title, position_level: position_level) }

      before do
        EmploymentTenure.find_by!(company_teammate: employee_teammate, company: organization).update!(position: req_position)
        create(:position_assignment, position: req_position, assignment: assignment, assignment_type: "required")
        create(:assignment_check_in,
          teammate: employee_teammate,
          assignment: assignment,
          check_in_started_on: Date.new(2026, 3, 15),
          employee_completed_at: nil,
          manager_completed_at: nil,
          manager_rating: nil,
          manager_private_notes: nil)
        sign_in_as_teammate_for_request(employee_person, organization)
      end

      it "renders position connection as narrative copy with blueprint energy" do
        PositionAssignment.find_by!(position: req_position, assignment: assignment).update!(
          min_estimated_energy: 20,
          max_estimated_energy: 40
        )
        get assignment_show_path
        doc = Nokogiri::HTML(response.body)
        connection = doc.at_css(".position-connection")
        expect(connection).to be_present
        normalized = connection.text.squish
        expect(normalized).to include("#{assignment.title} is required for #{req_title.external_title}")
        expect(normalized).to include("between 20% - 40%")
        expect(normalized).to include("According to the position blueprint")
        expect(connection.at_css("a.position-connection-key[href*='#{req_position.id}'][target='_blank']")).to be_present
      end
    end

    context "when latest finalized is within the check-in early window and the open check-in is fresh on the employee side" do
      let!(:_finalized_assignment_check_in) do
        create(:assignment_check_in, :finalized,
          teammate: employee_teammate,
          assignment: assignment,
          official_check_in_completed_at: 5.days.ago)
      end
      let!(:_open_assignment_check_in) do
        create(:assignment_check_in,
          teammate: employee_teammate,
          assignment: assignment,
          check_in_started_on: Date.current,
          official_check_in_completed_at: nil,
          actual_energy_percentage: 35,
          employee_rating: nil,
          manager_rating: nil,
          official_rating: nil,
          employee_private_notes: nil,
          manager_private_notes: nil,
          shared_notes: nil,
          employee_completed_at: nil,
          manager_completed_at: nil,
          manager_completed_by_teammate: nil,
          finalized_by_teammate: nil)
      end

      before { sign_in_as_teammate_for_request(employee_person, organization) }

      it "shows the early check-in banner with assignment title and early check-in link" do
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include("checked in recently on")
        expect(response.body).to include(assignment.title)
        expect(response.body).to include("click here to check in early.")
        expect(response.body).to include("fresh-single-check-in-toggle-#{_open_assignment_check_in.id}")
      end

      it "renders Associated Goals on the teammate assignment page" do
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include("Associated Goals")
      end

      it "renders Consult OG evidence and a collapsed manual prompt between observations and linked goals" do
        create(:assignment_outcome, assignment: assignment, description: "Deliver weekly demos", outcome_type: "quantitative")
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include("Consult OG for evidence")
        expect(response.body).to include("Promote or dismiss these on Slack moments")
        expect(response.body).not_to include("stronger model")
        expect(response.body).to include("check-in-get-evidence-manually")
        expect(response.body).to include("Paste into Claude or another AI assistant")
        expect(response.body).to include("data-controller=\"clipboard\"")
        expect(response.body).to include("Copy prompt")
        expect(response.body).to include("observation-based check-in about")
        expect(response.body).to include("- Deliver weekly demos")

        body = response.body
        expect(body.index("research-observations")).to be < body.index("Consult OG for evidence")
        expect(body.index("check-in-get-evidence-manually")).to be < body.index("Associated Goals")
      end

      it "renders expected outcomes as markdown in assignment details" do
        create(:assignment_outcome, assignment: assignment, description: "**Bold outcome**", outcome_type: "quantitative")
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include("<strong>Bold outcome</strong>")
      end

      it "links current period observations to the observations index with observee and assignment (no timeframe)" do
        get assignment_show_path
        expect(response).to have_http_status(:success)

        doc = Nokogiri::HTML(response.body)
        link = doc.at_xpath("//a[contains(., 'View all observations involving')]")
        expect(link).to be_present
        expect(link.text).to include(employee_person.casual_name)
        expect(link.text).to include(assignment.title)

        href = link["href"]
        uri = URI.parse(href)
        params = Rack::Utils.parse_nested_query(uri.query)
        expect(uri.path).to eq(organization_observations_path(organization))
        expect(params["observee_ids"]).to eq([employee_teammate.id.to_s])
        expect(params["rateable_type"]).to eq("Assignment")
        expect(params["rateable_id"]).to eq(assignment.id.to_s)
        expect(params["timeframe"]).to be_nil
        expect(params["timeframe_start_date"]).to be_nil
        expect(params["timeframe_end_date"]).to be_nil
        expect(params["return_text"]).to eq("Back to 1-by-1 clarity check-in")
        expect(params["return_url"]).to eq(assignment_show_path)
      end

      it "links add observation from the observations card with observee and assignment" do
        get assignment_show_path
        expect(response).to have_http_status(:success)

        doc = Nokogiri::HTML(response.body)
        add_link = doc.at_xpath("//a[contains(., 'Add New Win, Challenge, or Note about')]")
        expect(add_link).to be_present
        expect(add_link.text).to include(employee_person.casual_name)
        expect(add_link.text).to include(assignment.title)

        href = add_link["href"]
        uri = URI.parse(href)
        params = Rack::Utils.parse_nested_query(uri.query)
        expect(uri.path).to eq(new_organization_observation_path(organization))
        expect(params["observee_ids"]).to eq([employee_teammate.id.to_s])
        expect(params["rateable_type"]).to eq("Assignment")
        expect(params["rateable_id"]).to eq(assignment.id.to_s)
        expect(params["return_text"]).to eq("Back to 1-by-1 clarity check-in")
        expect(params["return_url"]).to eq(assignment_show_path)
      end
    end

    context "with an associated goal" do
      let!(:associated_goal) do
        create(:goal,
          company_id: organization.id,
          creator: employee_teammate,
          owner: employee_teammate,
          title: "Linked Sample Goal",
          started_at: Time.current,
          goal_type: "inspirational_objective")
      end
      let!(:_goal_association) { create(:goal_association, associable: assignment, goal: associated_goal) }

      before { sign_in_as_teammate_for_request(employee_person, organization) }

      it "lists the goal with show link and View all goals for the teammate" do
        get assignment_show_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include(organization_goal_path(organization, associated_goal))
        expect(response.body).to include("Linked Sample Goal")
        expect(response.body).to include(my_growth_goals_organization_company_teammate_path(organization, employee_teammate))
        expect(response.body).to include("View all of #{employee_person.casual_name}'s goals")
      end

      context "when another teammate's goal is also associated with the assignment" do
        let(:other_person) { create(:person) }
        let!(:other_teammate) { create(:company_teammate, person: other_person, organization: organization) }
        let!(:other_private_goal) do
          create(:goal, :only_creator_and_owner,
            company_id: organization.id,
            creator: other_teammate,
            owner: other_teammate,
            title: "Other Teammate Secret Goal")
        end
        let!(:_other_association) { create(:goal_association, associable: assignment, goal: other_private_goal) }

        it "does not list the other teammate's private goal on the subject's assignment page" do
          get assignment_show_path
          expect(response).to have_http_status(:success)
          expect(response.body).to include("Linked Sample Goal")
          expect(response.body).not_to include("Other Teammate Secret Goal")
        end
      end
    end
  end

  describe "POST start_check_in" do
    let(:start_path) do
      start_check_in_organization_teammate_assignment_path(organization, employee_teammate, assignment)
    end

    before { sign_in_as_teammate_for_request(employee_person, organization) }

    it "shows the empty check-ins alert with Start a check-in when none exist yet" do
      get assignment_show_path
      expect(response).to have_http_status(:success)
      expect(response.body).to include("No Check-ins Found")
      expect(response.body).to include("Start a check-in")
      expect(response.body).to include(start_path)
      expect(AssignmentCheckIn.where(company_teammate: employee_teammate, assignment: assignment)).to be_empty
    end

    it "creates an open check-in and redirects back with notice when none exist yet" do
      expect(AssignmentCheckIn.where(company_teammate: employee_teammate, assignment: assignment)).to be_empty

      post start_path

      expect(response).to redirect_to(assignment_show_path(anchor: "check-in"))
      expect(flash[:notice]).to eq("Check-in started.")
      open = AssignmentCheckIn.where(company_teammate: employee_teammate, assignment: assignment).open.first
      expect(open).to be_present

      follow_redirect!
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Your check-in")
    end

    it "is idempotent when an open check-in already exists" do
      existing = create(:assignment_check_in,
        teammate: employee_teammate,
        assignment: assignment,
        employee_completed_at: nil,
        manager_completed_at: nil,
        manager_rating: nil,
        manager_private_notes: nil)

      expect do
        post start_path
      end.not_to change { AssignmentCheckIn.where(company_teammate: employee_teammate, assignment: assignment).count }

      expect(response).to redirect_to(assignment_show_path(anchor: "check-in"))
      expect(AssignmentCheckIn.where(company_teammate: employee_teammate, assignment: assignment).open.first).to eq(existing)
    end

    context "when the teammate has no assignment tenure" do
      before { assignment_tenure.destroy }

      it "creates an open check-in without creating a tenure" do
        expect(AssignmentTenure.where(company_teammate: employee_teammate, assignment: assignment)).to be_empty

        post start_path

        expect(response).to redirect_to(assignment_show_path(anchor: "check-in"))
        expect(flash[:notice]).to eq("Check-in started.")
        open = AssignmentCheckIn.where(company_teammate: employee_teammate, assignment: assignment).open.first
        expect(open).to be_present
        expect(open.actual_energy_percentage).to be_nil
        expect(AssignmentTenure.where(company_teammate: employee_teammate, assignment: assignment)).to be_empty

        follow_redirect!
        expect(response).to have_http_status(:success)
        expect(response.body).to include("Your check-in")
      end
    end
  end

  describe "POST force_close_open_check_in" do
    let!(:open_check_in) { AssignmentCheckIn.find_or_create_open_for(employee_teammate, assignment) }
    let(:force_close_path) do
      force_close_open_check_in_organization_teammate_assignment_path(organization, employee_teammate, assignment)
    end

    before do
      assignment_tenure.update!(ended_at: Date.current)
    end

    context "when the employee force-closes and manager has no values" do
      before do
        open_check_in.update!(
          manager_rating: nil,
          manager_private_notes: nil,
          employee_private_notes: "I started this",
          actual_energy_percentage: 25
        )
        sign_in_as_teammate_for_request(employee_person, organization)
      end

      it "closes the check-in as non-rated, keeps values, does not touch tenure, and stays on 1by1" do
        ended_tenure_id = assignment_tenure.id
        expect do
          post force_close_path
        end.to have_enqueued_job(CheckIns::NotifyForceCloseJob)

        expect(response).to redirect_to(assignment_show_path)
        expect(flash[:notice]).to eq("That check-in was force closed.")

        open_check_in.reload
        expect(open_check_in).to be_closed
        expect(open_check_in.official_rating).to be_nil
        expect(open_check_in.employee_private_notes).to eq("I started this")
        expect(open_check_in.actual_energy_percentage).to eq(25)
        expect(open_check_in.shared_notes).to include("Check-in was force closed by")
        expect(open_check_in.finalized_by_teammate).to eq(employee_teammate)
        expect(AssignmentTenure.where(id: ended_tenure_id).count).to eq(1)
        expect(AssignmentCheckIn.where(company_teammate: employee_teammate, assignment: assignment).open.first).to be_nil
      end
    end

    context "when there is an active assignment tenure" do
      before do
        assignment_tenure.update!(ended_at: nil)
        open_check_in.update!(manager_rating: nil, manager_private_notes: nil, actual_energy_percentage: 0)
        sign_in_as_teammate_for_request(employee_person, organization)
      end

      it "does not force close" do
        expect do
          post force_close_path
        end.not_to have_enqueued_job(CheckIns::NotifyForceCloseJob)

        expect(open_check_in.reload).to be_open
        expect(response).to redirect_to(assignment_show_path)
        expect(flash[:alert]).to include("Active assignments can't force close")
      end
    end

    context "when the employee tries to force close and the manager has values" do
      before do
        open_check_in.update!(manager_private_notes: "Manager has input")
        sign_in_as_teammate_for_request(employee_person, organization)
      end

      it "does not force close" do
        expect do
          post force_close_path
        end.not_to have_enqueued_job(CheckIns::NotifyForceCloseJob)

        expect(open_check_in.reload).to be_open
        expect(response).to redirect_to(assignment_show_path)
        expect(flash[:alert]).to include("manager still has values")
      end
    end

    context "when the manager force-closes and the employee has values" do
      let(:manager_person) { create(:person) }
      let!(:manager_teammate) do
        create(:company_teammate, person: manager_person, organization: organization, can_manage_employment: true)
      end

      before do
        create(:employment_tenure,
          teammate: manager_teammate,
          company: organization,
          started_at: 1.year.ago,
          ended_at: nil)
        EmploymentTenure.find_by!(company_teammate: employee_teammate, company: organization).update!(manager_teammate: manager_teammate)
        open_check_in.update!(
          employee_private_notes: "Employee started",
          employee_rating: "meeting",
          actual_energy_percentage: 40
        )
        sign_in_as_teammate_for_request(manager_person, organization)
      end

      it "force closes and preserves employee content" do
        expect do
          post force_close_path
        end.to have_enqueued_job(CheckIns::NotifyForceCloseJob)

        expect(response).to redirect_to(assignment_show_path)
        expect(flash[:notice]).to eq("That check-in was force closed.")

        open_check_in.reload
        expect(open_check_in).to be_closed
        expect(open_check_in.official_rating).to be_nil
        expect(open_check_in.employee_private_notes).to eq("Employee started")
        expect(open_check_in.employee_rating).to eq("meeting")
        expect(open_check_in.finalized_by_teammate).to eq(manager_teammate)
        expect(open_check_in.shared_notes).to include(manager_person.casual_name)
      end
    end
  end

  describe "assignment experience feedback" do
    before { sign_in_as_teammate_for_request(employee_person, organization) }

    it "shows the latest submitted feedback and update control in research" do
      create(
        :assignment_survey_response,
        :complete,
        company_teammate: employee_teammate,
        assignment: assignment,
        personal_alignment: "like",
        submitted_at: 2.days.ago
      )

      get assignment_show_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include("assignment experience feedback")
      expect(response.body).to include("Latest submission")
      expect(response.body).to include("Personal alignment")
      expect(response.body).to include("personal-alignment-display__group")
      expect(response.body).to include("btn-likert-4 is-selected")
      expect(response.body).to include("Only If Necessary")
      expect(response.body).to include("Like")
      expect(response.body).to include("Give feedback")
      expect(response.body).to include("research-survey-feedback")
    end

    it "shows full feedback history for the assignment" do
      create(
        :assignment_survey_response,
        :complete,
        company_teammate: employee_teammate,
        assignment: assignment,
        understandable_rating: 3,
        possible_rating: 3,
        relevant_rating: 3,
        personal_alignment: "neutral",
        submitted_at: 5.days.ago
      )
      create(
        :assignment_survey_response,
        :complete,
        company_teammate: employee_teammate,
        assignment: assignment,
        understandable_rating: 6,
        possible_rating: 6,
        relevant_rating: 6,
        personal_alignment: "love",
        submitted_at: 1.day.ago
      )

      get assignment_show_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Latest submission")
      expect(response.body).to include("Earlier submission")
      expect(response.body).to include("btn-likert-6 is-selected")
      expect(response.body).to include("btn-likert-3 is-selected")
      expect(response.body).to include("Love")
      expect(response.body).to include("Neutral")
    end

    it "shows muted copy when personal alignment was not submitted" do
      create(
        :assignment_survey_response,
        :complete,
        company_teammate: employee_teammate,
        assignment: assignment,
        personal_alignment: nil,
        submitted_at: 2.days.ago
      )

      get assignment_show_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Personal Alignment was not filled out during this survey submission")
      expect(response.body).not_to include("personal-alignment-display__group")
    end

    it "shows the update control when no feedback exists yet" do
      get assignment_show_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include("No feedback submitted yet for this assignment")
      expect(response.body).to include("Give feedback")
    end

  end
end
