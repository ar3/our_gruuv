# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Huddles series", type: :request do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, :assigned_employee, person: person, organization: organization) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.week.ago, ended_at: nil)
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET /organizations/:organization_id/huddles" do
    it "renders the series directory with page help and switcher" do
      get organization_huddles_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Huddles")
      expect(response.body).to include("All Huddles")
      expect(response.body).to include("allHuddlesPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("My Huddles")
      expect(response.body).to include("Today&#39;s Huddles")
      expect(response.body).to include("Huddles Review")
      expect(response.body).to include(my_huddles_path)
      expect(response.body).to include(huddles_path)
      expect(response.body).to include(huddles_review_organization_path(organization))
    end

    it "is the default-nav and Also Menu landing" do
      get organization_start_here_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization_huddles_path(organization))
      expect(response.body).to include("Huddles")
      expect(response.body).to include(my_huddles_path)
    end

    it "lands Also Menu on All Huddles in content-first chrome" do
      UserPreference.for_person(person).update_preference(:nav_layout, "content_first")

      get organization_huddles_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("content-first-nav")
      expect(response.body).to include(organization_huddles_path(organization))
      expect(response.body).to include("All Huddles")
    end
  end

  describe "GET huddle series pages" do
    it "renders My Huddles with the series switcher and page help" do
      get my_huddles_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Huddles")
      expect(response.body).to include("My Huddles")
      expect(response.body).to include("myHuddlesPageHelp")
      expect(response.body).to include("Goal of this page")
    end

    it "renders Today's Huddles with the series switcher, page help, and start CTA" do
      get huddles_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Today&#39;s Huddles")
      expect(response.body).to include("todaysHuddlesPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Start New Huddle")
      expect(response.body).to include("S.E.E. 20 Huddles")
    end

    it "renders Huddles Review with the series switcher and page help" do
      get huddles_review_organization_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Huddles Review")
      expect(response.body).to include("huddlesReviewPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Huddles")
    end
  end
end
