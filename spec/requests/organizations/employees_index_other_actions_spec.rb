# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::Employees index other actions", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }

  before do
    sign_in_as_teammate_for_request(person, organization)
  end

  it "shows company teammates download in Other Teammate tools for employment managers" do
    teammate = person.company_teammates.find_by!(organization: organization)
    teammate.update!(can_manage_employment: true, first_employed_at: 1.year.ago, last_terminated_at: nil)

    get organization_employees_path(organization)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Other Teammate tools:")
    expect(response.body).to include("Employee Hierarchy")
    expect(response.body).to include("view=vertical_hierarchy")
    expect(response.body).to include("Download company teammates (CSV)")
    expect(response.body).to include(download_organization_bulk_downloads_path(organization, type: "company_teammates"))
    expect(response.body).not_to include("Other actions")
  end

  it "shows disabled download with muted warning icon when lacking manage employment" do
    teammate = person.company_teammates.find_by!(organization: organization)
    teammate.update!(can_manage_employment: false, first_employed_at: 1.year.ago, last_terminated_at: nil)

    get organization_employees_path(organization)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Other Teammate tools:")
    expect(response.body).to include("Download company teammates (CSV)")
    expect(response.body).to include('aria-disabled="true"')
    expect(response.body).to include("Requires employment management permission")
    expect(response.body).to include("bi-exclamation-triangle")
    expect(response.body).not_to include("Other actions")
  end

  it "shows Talent Density disabled with a reason for teammates without reports or employment management" do
    teammate = person.company_teammates.find_by!(organization: organization)
    teammate.update!(can_manage_employment: false, first_employed_at: 1.year.ago, last_terminated_at: nil)

    get organization_employees_path(organization)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Talent Density")
    expect(response.body).to include("Requires direct reports or employment management permission")
    expect(response.body).not_to include(%(href="#{organization_talent_density_path(organization)}"))
  end
end
