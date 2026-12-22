require "rails_helper"

RSpec.describe "Organizations::Sitemap", type: :request do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: organization, can_manage_maap: true) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    teammate.update!(first_employed_at: 1.year.ago)
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET /organizations/:organization_id/sitemap" do
    it "returns success and lists accessible pages" do
      get organization_sitemap_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Sitemap")
      expect(response.body).to include("Inboxes")
      expect(response.body).to include("All Huddles")
      expect(response.body).to include("Kudos Points Center")
      expect(response.body).to include(organization_kudos_points_center_path(organization))
      expect(response.body).to include("Check-ins")
      expect(response.body).to include("Coach Inbox")
      expect(response.body).to include("Expectations Compliance")
      expect(response.body).to include("Milestones &amp; Abilities")
      expect(response.body).to include("Grow by Abilities")
      expect(response.body).to include(my_growth_abilities_organization_company_teammate_path(organization, teammate))
      expect(response.body).to include("#{organization.name} Library")
      expect(response.body).to include("Also known as")
    end

    it "lists Award Milestone and describes bulk award as a later manager override" do
      teammate.update!(can_manage_employment: true)

      get organization_sitemap_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Award Milestone")
      expect(response.body).to include(new_organization_teammate_milestone_path(organization))
      expect(response.body).to include("Anyone can open this form")
      expect(response.body).to include("the teammate picker is the stop")
      expect(response.body).to include("Bulk award milestones")
      expect(response.body).to include("Manager override to award or adjust many milestones at once")
      expect(response.body).to include("Grow by Abilities")
    end
  end
end
