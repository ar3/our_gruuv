# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::TeammateMilestones", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: organization) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    teammate.update!(first_employed_at: 1.year.ago)
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET /organizations/:organization_id/teammate_milestones/new" do
    it "renders the Award Milestone form for any active teammate" do
      get new_organization_teammate_milestone_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Award Milestone")
      expect(response.body).to include("Select who should be awarded a milestone")
      expect(response.body).to include(select_teammate_organization_teammate_milestones_path(organization))
      expect(response.body).to include("Award Milestone")
    end
  end

  describe "GET /organizations/:organization_id/teammate_milestones/select_teammate" do
    it "stops someone with no eligible recipients at the picker" do
      get select_teammate_organization_teammate_milestones_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Select Teammate")
      expect(response.body).to include("No Teammates Available")
    end
  end
end
