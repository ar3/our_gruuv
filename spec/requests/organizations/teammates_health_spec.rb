# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::TeammatesHealth", type: :request do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) do
    create(:teammate, person: person, organization: organization, first_employed_at: 1.month.ago, last_terminated_at: nil)
  end

  before do
    create(:employment_tenure, company_teammate: teammate, company: organization, started_at: 1.month.ago, ended_at: nil)
    sign_in_as_teammate_for_request(person, organization)
  end

  it "renders Teammates Health with object-lens chrome and page help" do
    get organization_teammates_health_path(organization)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Teammates Health")
    expect(response.body).to include("teammatesHealthPageHelp")
    expect(response.body).to include("OGOs Given")
    expect(response.body).to include("Goal Confidence")
    expect(response.body).to include("Required Clarity Check-Ins")
    expect(response.body).to include("Switch object")
    expect(response.body).to include("Switch page type")
    expect(response.body).to include("No department")
  end

  it "renders Teammates list with object-lens switchers" do
    get organization_employees_path(organization)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Teammates")
    expect(response.body).to include("Switch object")
    expect(response.body).to include("Switch page type")
  end

  it "renders Who is doing what insights with Teammates object-lens" do
    allow_any_instance_of(OrganizationPolicy).to receive(:view_observations?).and_return(true)

    get organization_insights_who_is_doing_what_path(organization)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Insights: Who is doing what")
    expect(response.body).to include("Switch object")
    expect(response.body).to include("Switch page type")
  end
end
