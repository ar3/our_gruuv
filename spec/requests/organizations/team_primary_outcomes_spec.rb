# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Team primary outcomes", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:team) { create(:team, company: organization, name: "Platform") }
  let(:assignment) { create(:assignment, company: organization, title: "Incident Commander") }
  let!(:need) { create(:team_assignment_need, team: team, assignment: assignment) }
  let!(:outcome) do
    create(:assignment_outcome, assignment: assignment, description: "Incidents resolved within SLA")
  end

  let(:teammate) do
    create(:teammate, person: person, organization: organization,
           first_employed_at: 1.year.ago, last_terminated_at: nil,
           can_manage_departments_and_teams: true)
  end

  before do
    create(:team_member, team: team, company_teammate: teammate)
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET team show" do
    it "prompts team admins to pick primary outcomes when none are selected" do
      get organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Primary Outcomes")
      expect(response.body).to include("Team admin: pick primary outcomes")
      expect(response.body).to include(manage_primary_outcomes_organization_team_path(organization, team))
    end

    it "lists selected primary outcomes above team assignments" do
      create(:team_primary_outcome, team: team, assignment_outcome: outcome)

      get organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("You can rely on #{team.name} to work together to produce the following outcomes")
      expect(response.body).to include("Incidents resolved within SLA")
      expect(response.body).to include("Incident Commander")
      expect(response.body).to include("markdown-content--bordered")
      expect(response.body).to include("assignment-outcome--quantitative")
      expect(response.body).to include("Quantitative Outcomes")
      expect(response.body).to include("—")
      expect(response.body).not_to include(">From")
      expect(response.body).not_to match(/badge[^>]*>\s*Quantitative/)
      expect(response.body.index("Primary Outcomes")).to be < response.body.index("Team Assignments")
      expect(response.body.index("You can rely on #{team.name}")).to be < response.body.index("Quantitative Outcomes")
      expect(response.body.index("Incidents resolved within SLA")).to be < response.body.index("Incident Commander")
    end

    it "renders primary outcome descriptions as markdown" do
      outcome.update!(description: "Incidents resolved **within SLA**")
      create(:team_primary_outcome, team: team, assignment_outcome: outcome)

      get organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("<strong>within SLA</strong>")
      expect(response.body).not_to include("Incidents resolved **within SLA**")
    end
  end

  describe "GET manage_primary_outcomes" do
    it "renders candidate outcomes from needed assignments" do
      get manage_primary_outcomes_organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("What outcomes is this team for?")
      expect(response.body).to include("Incidents resolved within SLA")
      expect(response.body).to include("Incident Commander")
      expect(response.body).to include("Manage members")
      expect(response.body).to include("Manage team assignments")
      expect(response.body).to include(manage_members_organization_team_path(organization, team))
      expect(response.body).to include(manage_assignment_needs_organization_team_path(organization, team))
    end

    it "lists outcomes from assignments held by team members" do
      member_assignment = create(:assignment, company: organization, title: "Docs Maintainer")
      create(:assignment_outcome, assignment: member_assignment, description: "Docs stay current")
      create(:assignment_tenure, teammate: teammate, assignment: member_assignment, anticipated_energy_percentage: 40)

      outsider = create(:teammate, organization: organization, first_employed_at: 1.year.ago, last_terminated_at: nil)
      outsider_assignment = create(:assignment, company: organization, title: "Outside Work")
      create(:assignment_outcome, assignment: outsider_assignment, description: "Outside outcome")
      create(:assignment_tenure, teammate: outsider, assignment: outsider_assignment, anticipated_energy_percentage: 40)

      get manage_primary_outcomes_organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Docs Maintainer")
      expect(response.body).to include("Docs stay current")
      expect(response.body).to include("Held by a team member")
      expect(response.body).not_to include("Outside Work")
      expect(response.body).not_to include("Outside outcome")
      expect(response.body.index("Incident Commander")).to be < response.body.index("Docs Maintainer")
    end

    it "shows assignments that have no outcomes to choose from" do
      empty_assignment = create(:assignment, company: organization, title: "On-call Support")
      create(:team_assignment_need, team: team, assignment: empty_assignment)

      get manage_primary_outcomes_organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("On-call Support")
      expect(response.body).to include("No outcomes to choose from on this assignment.")
    end

    it "makes member and assignment links prominent when no outcomes can be chosen" do
      need.destroy!
      outcome.destroy!

      get manage_primary_outcomes_organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("This team has no assignment outcomes to choose from yet.")
      expect(response.body).to include("Manage members")
      expect(response.body).to include("Manage team assignments")
      expect(response.body).to include("btn btn-primary")
    end
  end

  describe "PATCH update_primary_outcomes" do
    it "saves selected primary outcomes" do
      patch update_primary_outcomes_organization_team_path(organization, team), params: {
        assignment_outcome_ids: [outcome.id]
      }

      expect(response).to redirect_to(organization_team_path(organization, team))
      expect(team.team_primary_outcomes.pluck(:assignment_outcome_id)).to eq([outcome.id])
    end

    it "can save a Required Activity/Output as a primary outcome" do
      activity = create(:assignment_outcome, :activity_or_output, assignment: assignment)

      get manage_primary_outcomes_organization_team_path(organization, team)
      expect(response.body).to include("Required Activity/Output")
      expect(response.body).to include("Publish the weekly customer brief")

      patch update_primary_outcomes_organization_team_path(organization, team), params: {
        assignment_outcome_ids: [activity.id]
      }

      expect(team.team_primary_outcomes.pluck(:assignment_outcome_id)).to eq([activity.id])
    end

    it "attaches a member-held assignment as required when one of its outcomes is selected" do
      member_assignment = create(:assignment, company: organization, title: "Docs Maintainer")
      member_outcome = create(:assignment_outcome, assignment: member_assignment, description: "Docs stay current")
      create(:assignment_tenure, teammate: teammate, assignment: member_assignment, anticipated_energy_percentage: 40)

      patch update_primary_outcomes_organization_team_path(organization, team), params: {
        assignment_outcome_ids: [member_outcome.id]
      }

      expect(team.team_primary_outcomes.pluck(:assignment_outcome_id)).to eq([member_outcome.id])
      expect(team.team_assignment_needs.find_by(assignment_id: member_assignment.id).need_type).to eq("required")
    end

    it "keeps the assignment need when primary outcomes are cleared" do
      create(:team_primary_outcome, team: team, assignment_outcome: outcome)

      patch update_primary_outcomes_organization_team_path(organization, team), params: {
        assignment_outcome_ids: []
      }

      expect(team.team_primary_outcomes).to be_empty
      expect(team.team_assignment_needs.where(assignment_id: assignment.id)).to exist
    end

    it "ignores outcomes from assignments the team does not need and members do not hold" do
      other_assignment = create(:assignment, company: organization)
      other_outcome = create(:assignment_outcome, assignment: other_assignment, description: "Elsewhere")

      patch update_primary_outcomes_organization_team_path(organization, team), params: {
        assignment_outcome_ids: [outcome.id, other_outcome.id]
      }

      expect(team.team_primary_outcomes.pluck(:assignment_outcome_id)).to eq([outcome.id])
      expect(team.team_assignment_needs.where(assignment_id: other_assignment.id)).to be_empty
    end
  end
end
