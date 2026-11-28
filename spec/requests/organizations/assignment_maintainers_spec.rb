# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organization assignment maintainers", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let!(:teammate) do
    create(:teammate, :assigned_employee, :maap_manager, person: person, organization: organization)
  end
  let(:assignment) { create(:assignment, company: organization) }
  let!(:other) { create(:teammate, :assigned_employee, organization: organization) }

  before { sign_in_as_teammate_for_request(person, organization) }

  it "allows MAAP admins to manage the single maintainer" do
    get organization_assignment_maintainers_path(organization, assignment)
    expect(response).to have_http_status(:success)
    expect(response.body).to include("Manage Maintainer")
    expect(response.body).to include(other.person.display_name)
    expect(response.body).to include("Create new MAAP Maintainers team")
    expect(response.body).to include("People")
    expect(response.body).to include("<optgroup label=\"People\">")

    patch organization_assignment_maintainers_path(organization, assignment),
          params: { maintainer_key: "CompanyTeammate_#{other.id}" }

    expect(response).to redirect_to(organization_assignment_path(organization, assignment))
    expect(assignment.reload.maintainer).to eq(other)

    get organization_assignment_path(organization, assignment)
    expect(response.body).to include("Maintainer")
    expect(response.body).to include(other.person.display_name)
  end

  it "creates a MAAP Maintainers team from the special option and sets it as maintainer" do
    get organization_assignment_maintainers_path(organization, assignment)
    expect(response.body).to include("__create_maap_maintainers_team__")
    expect(response.body).to include("Search teammates...")
    expect(response.body).to include("#{assignment.title} Maintainers")

    expect {
      patch organization_assignment_maintainers_path(organization, assignment),
            params: {
              maintainer_key: ObjectMaintainers::CandidateOptions::CREATE_MAAP_MAINTAINERS_KEY,
              maap_maintainers_team: {
                name: "Support Assignment Maintainers",
                member_ids: [ teammate.id, other.id ]
              }
            }
    }.to change(Team, :count).by(1)

    team = Team.order(:id).last
    expect(team.team_type).to eq("maap_maintainers")
    expect(team.name).to eq("Support Assignment Maintainers")
    expect(team.company_teammates).to include(teammate, other)
    expect(assignment.reload.maintainer).to eq(team)
    expect(response).to redirect_to(organization_assignment_path(organization, assignment))
  end

  it "suggests a unique default team name and banners when a team is selected" do
    create(:team, company: organization, name: "#{assignment.title} Maintainers")
    existing = create(:team, :maap_maintainers, company: organization, name: "Existing Maintainers")
    create(:object_maintainer, maintainable: assignment, maintainer: existing)

    get organization_assignment_maintainers_path(organization, assignment)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("#{assignment.title} Maintainers (2)")
    expect(response.body).to include("To change who is on this team")
    expect(response.body).to include(organization_team_path(organization, existing))
  end

  context "as an existing maintainer without MAAP" do
    let!(:teammate) { create(:teammate, :assigned_employee, person: person, organization: organization) }

    before do
      create(:object_maintainer, maintainable: assignment, company_teammate: teammate)
    end

    it "can open the manage page and cannot abandon coverage" do
      get organization_assignment_maintainers_path(organization, assignment)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("cannot leave yourself without coverage")

      patch organization_assignment_maintainers_path(organization, assignment),
            params: { maintainer_key: "CompanyTeammate_#{other.id}" }

      expect(assignment.reload.maintainer).to eq(teammate)
    end
  end
end

