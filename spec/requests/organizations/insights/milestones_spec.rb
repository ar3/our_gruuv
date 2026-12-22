# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::Insights::Milestones", type: :request do
  include ActiveJob::TestHelper

  let(:company) { create(:organization, :company) }
  let(:person) { create(:person) }
  let!(:teammate) { create(:company_teammate, organization: company, person: person) }
  let(:ability) { create(:ability, company: company, name: "Product Craft") }
  let!(:milestone) do
    create(
      :teammate_milestone,
      company_teammate: teammate,
      ability: ability,
      certifying_teammate: teammate,
      milestone_level: 3,
      attained_at: 2.days.ago,
      public_profile_published_at: 1.day.ago,
      certificate_style: "classic"
    )
  end

  describe "GET /organizations/:organization_id/insights/milestones" do
    before { sign_in_as_teammate_for_request(person, company) }

    it "renders all four sections and page help" do
      get organization_insights_milestones_path(company)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Insights: Milestones")
      expect(response.body).to include("insightsMilestonesPageHelp")
      expect(response.body).to include("Milestones earned (by week)")
      expect(response.body).to include("Top awarders")
      expect(response.body).to include("Top co-signers")
      expect(response.body).to include("Abilities in motion")
      expect(response.body).to include("Notifications &amp; announcements")
      expect(response.body).to include("Certificate views")
      expect(response.body).to include("Sharing &amp; LinkedIn")
      expect(response.body).to include("Certificate styles chosen")
    end
  end

  describe "POST /organizations/:organization_id/teammate_milestones/:id/track_certificate_event" do
    before { sign_in_as_teammate_for_request(person, company) }

    it "enqueues a share event job and returns 202" do
      expect {
        post track_certificate_event_organization_teammate_milestone_path(company, milestone),
             params: { event_action: "linkedin_post" }
      }.to have_enqueued_job(TrackedEventJob).with(hash_including(
        organization_id: company.id,
        subject_type: "TeammateMilestone",
        subject_id: milestone.id,
        event_type: MilestoneCertificates::EventTracker::SHARE_LINKEDIN_POST,
        actor_person_id: person.id
      ))

      expect(response).to have_http_status(:accepted)
    end
  end

  describe "public certificate anonymous view tracking" do
    it "enqueues an anonymous view job when visited logged out with a browser UA" do
      expect {
        get person_milestone_certificate_path(person, milestone),
            headers: { "HTTP_USER_AGENT" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)" }
      }.to have_enqueued_job(TrackedEventJob).with(hash_including(
        organization_id: company.id,
        subject_type: "TeammateMilestone",
        subject_id: milestone.id,
        event_type: MilestoneCertificates::EventTracker::ANONYMOUS_VIEW,
        actor_person_id: nil
      ))

      expect(response).to have_http_status(:success)
    end
  end
end
