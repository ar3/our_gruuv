# frozen_string_literal: true

require "rails_helper"

RSpec.describe Organizations::CompanyTeammates::Jira::OauthController, type: :controller do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { create(:company_teammate, person: person, organization: organization) }
  let(:other_person) { create(:person) }
  let(:other_teammate) { create(:company_teammate, person: other_person, organization: organization) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    teammate.update!(first_employed_at: 1.year.ago)
    create(:employment_tenure, teammate: other_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    other_teammate.update!(first_employed_at: 1.year.ago)
    sign_in_as_teammate(person, organization)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("ATLASSIAN_CLIENT_ID").and_return("atlassian-client-id")
    allow(ENV).to receive(:[]).with("ATLASSIAN_CLIENT_SECRET").and_return("atlassian-client-secret")
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("ATLASSIAN_OAUTH_SCOPE", "read:jira-work read:jira-user write:jira-work offline_access")
                               .and_return("read:jira-work read:jira-user write:jira-work offline_access")
  end

  describe "GET #authorize" do
    it "redirects to Atlassian OAuth with Jira work scopes" do
      get :authorize, params: {
        organization_id: organization.id,
        company_teammate_id: teammate.id,
        source: "identities"
      }

      expect(response).to have_http_status(:redirect)
      expect(response.location).to include("auth.atlassian.com/authorize")
      expect(response.location).to include("read%3Ajira-work")
      expect(response.location).to include("write%3Ajira-work")
      expect(response.location).to include("offline_access")
    end

    it "does not allow connecting Jira for another teammate" do
      get :authorize, params: {
        organization_id: organization.id,
        company_teammate_id: other_teammate.id
      }

      expect(response).to redirect_to(organization_company_teammate_path(organization, other_teammate))
      expect(flash[:alert]).to include("yourself")
    end
  end
end
