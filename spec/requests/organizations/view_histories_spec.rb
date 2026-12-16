# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::ViewHistories", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person, first_name: "Amy", last_name: "Chen") }
  let!(:teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }
  let(:assignment) { create(:assignment, company: organization, title: "Incident Response") }

  before do
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET /organizations/:organization_id/view_history" do
    it "renders view history for an assignment the teammate can show" do
      create(
        :page_visit,
        person: person,
        url: organization_assignment_path(organization, assignment),
        visited_at: Time.current,
        visit_count: 2
      )

      get organization_view_history_path(organization, item_type: "Assignment", item_id: assignment.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Who has viewed this")
      expect(response.body).to include("objectViewHistoryPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Viewed current version")
      expect(response.body).to include("All viewers")
      expect(response.body).to include(person.casual_name)
      expect(response.body).to include("Haven’t viewed current version")
      expect(response.body).to include("/view_history/not_current")
      expect(response.body).to include("item_type=Assignment")
      expect(response.body).to include("item_id=#{assignment.id}")
    end

    it "returns not found for an unknown item type" do
      get organization_view_history_path(organization, item_type: "Organization", item_id: organization.id)

      expect(response).to have_http_status(:not_found)
    end

    it "returns not found when the record belongs to another organization" do
      other_org = create(:organization)
      other_assignment = create(:assignment, company: other_org)

      get organization_view_history_path(organization, item_type: "Assignment", item_id: other_assignment.id)

      expect(response).to have_http_status(:not_found)
    end

    it "does not open view history for a goal the teammate cannot show" do
      owner = create(:teammate, :unassigned_employee, organization: organization)
      private_goal = create(
        :goal,
        creator: owner,
        owner: owner,
        company: organization,
        privacy_level: "only_creator",
        title: "Private goal"
      )

      get organization_view_history_path(organization, item_type: "Goal", item_id: private_goal.id)

      expect(response).not_to have_http_status(:success)
    end
  end

  describe "GET /organizations/:organization_id/view_history/not_current" do
    it "lists employed teammates who have not viewed the current version" do
      other_person = create(:person, first_name: "Riley", last_name: "Ng")
      create(:teammate, :unassigned_employee, person: other_person, organization: organization)

      get organization_view_history_not_current_path(organization, item_type: "Assignment", item_id: assignment.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Haven’t viewed current version")
      expect(response.body).to include("objectViewHistoryNotCurrentPageHelp")
      expect(response.body).to include("Never viewed")
      expect(response.body).to include("Viewed an earlier version")
      expect(response.body).to include(person.casual_name)
      expect(response.body).to include(other_person.casual_name)
    end
  end
end
