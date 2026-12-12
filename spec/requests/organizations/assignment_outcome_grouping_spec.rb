# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assignment outcome grouping", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let!(:manager_teammate) do
    create(:teammate, :unassigned_employee, person: person, organization: organization,
           can_manage_employment: true, can_manage_maap: true)
  end
  let(:assignment) { create(:assignment, company: organization, title: "Grouped Assignment") }
  let!(:quantitative_later) do
    create(:assignment_outcome, assignment: assignment, outcome_type: "quantitative", description: "Item 10 ships")
  end
  let!(:quantitative_earlier) do
    create(:assignment_outcome, assignment: assignment, outcome_type: "quantitative", description: "Item 2 ships")
  end
  let!(:sentiment) do
    create(:assignment_outcome, :sentiment, assignment: assignment, description: "Team agrees: we are clear")
  end
  let!(:activity) do
    create(:assignment_outcome, :activity_or_output, assignment: assignment, description: "Publish the weekly brief")
  end

  before do
    PaperTrail.enabled = false
    sign_in_as_teammate_for_request(person, organization)
  end

  after { PaperTrail.enabled = true }

  def expect_grouped_outcomes(body)
    expect(body).to include("Quantitative Outcomes")
    expect(body).to include("Sentiment Outcomes")
    expect(body).to include("Required Activities/Outputs")
    expect(body.index("Quantitative Outcomes")).to be < body.index("Sentiment Outcomes")
    expect(body.index("Sentiment Outcomes")).to be < body.index("Required Activities/Outputs")
    expect(body.index("Item 2 ships")).to be < body.index("Item 10 ships")
    expect(body.index("Item 10 ships")).to be < body.index("Team agrees: we are clear")
    expect(body.index("Team agrees: we are clear")).to be < body.index("Publish the weekly brief")
  end

  it "groups outcomes on the assignment show page and hides empty groups" do
    get organization_assignment_path(organization, assignment)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Grouped Assignment")
    expect_grouped_outcomes(response.body)
    expect(response.body).to include("assignment-outcome--quantitative")
    expect(response.body).to include("assignment-outcome--sentiment")
    expect(response.body).to include("assignment-outcome--activity_or_output")
    expect(response.body).not_to match(/badge[^>]*>\s*Quantitative/)
    expect(response.body).not_to match(/badge[^>]*>\s*Sentiment/)
    expect(response.body).not_to match(/badge[^>]*>\s*Required Activity\/Output/)

    activity.destroy!
    get organization_assignment_path(organization, assignment)
    expect(response.body).to include("Quantitative Outcomes")
    expect(response.body).not_to include("Required Activities/Outputs")
  end

  it "renders leading # and ## in outcomes as literal text, but ### as an h3" do
    assignment.assignment_outcomes.destroy_all
    create(:assignment_outcome, assignment: assignment, outcome_type: "quantitative",
           description: "# Count of launches")
    create(:assignment_outcome, assignment: assignment, outcome_type: "quantitative",
           description: "## Secondary metric")
    create(:assignment_outcome, assignment: assignment, outcome_type: "quantitative",
           description: "### Subsection detail")

    get organization_assignment_path(organization, assignment)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("# Count of launches")
    expect(response.body).to include("## Secondary metric")
    expect(response.body).to include("<h3>Subsection detail</h3>")
    expect(response.body).not_to match(/<h1[^>]*>Count of launches<\/h1>/)
    expect(response.body).not_to match(/<h2[^>]*>Secondary metric<\/h2>/)
  end

  it "groups outcomes on the assignment edit page" do
    get edit_organization_assignment_path(organization, assignment)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Edit Assignment")
    expect_grouped_outcomes(response.body)
  end

  it "orders assignment index badges by type and then alphanumeric description" do
    get organization_assignments_path(organization)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Grouped Assignment")
    expect(response.body.index("Item 2 ships")).to be < response.body.index("Item 10 ships")
    expect(response.body.index("Item 10 ships")).to be < response.body.index("Team agrees: we are clear")
    expect(response.body.index("Team agrees: we are clear")).to be < response.body.index("Publish the weekly brief")
  end

  it "groups outcomes on the public assignment page" do
    get organization_public_maap_assignment_path(organization, assignment)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Grouped Assignment")
    expect_grouped_outcomes(response.body)
  end

  it "groups selected primary outcomes across the whole team list" do
    team = create(:team, company: organization, name: "Platform")
    create(:team_assignment_need, team: team, assignment: assignment)
    create(:team_member, team: team, company_teammate: manager_teammate)
    manager_teammate.update!(can_manage_departments_and_teams: true)
    create(:team_primary_outcome, team: team, assignment_outcome: activity)
    create(:team_primary_outcome, team: team, assignment_outcome: quantitative_later)
    create(:team_primary_outcome, team: team, assignment_outcome: sentiment)
    create(:team_primary_outcome, team: team, assignment_outcome: quantitative_earlier)

    get organization_team_path(organization, team)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Primary Outcomes")
    expect_grouped_outcomes(response.body)
  end

  it "groups manage primary outcomes by type inside each assignment" do
    team = create(:team, company: organization, name: "Platform")
    create(:team_assignment_need, team: team, assignment: assignment)
    create(:team_member, team: team, company_teammate: manager_teammate)
    manager_teammate.update!(can_manage_departments_and_teams: true)

    get manage_primary_outcomes_organization_team_path(organization, team)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("What outcomes is this team for?")
    expect(response.body).to include("Grouped Assignment")
    expect_grouped_outcomes(response.body)
  end

  it "groups outcomes on proposal show and edit pages" do
    proposal = MaapProposals::CreateAssignmentEditDraft.call(
      assignment: assignment,
      proposer: manager_teammate
    ).value

    get organization_assignment_maap_proposal_path(organization, assignment, proposal)
    expect(response).to have_http_status(:success)
    expect_grouped_outcomes(response.body)

    get edit_organization_assignment_maap_proposal_path(organization, assignment, proposal)
    expect(response).to have_http_status(:success)
    expect(response.body).to include("Add outcome")
    expect(response.body).to include('data-maap-proposal-rows-append-value="true"')
    expect_grouped_outcomes(response.body)
  end
end
