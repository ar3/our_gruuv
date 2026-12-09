# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Clarity Library document links", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let!(:person_teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }
  let!(:assignment) { create(:assignment, company: organization, title: "Support Lead") }
  let!(:team) { create(:team, company: organization, name: "Support Guild") }
  let!(:ability) { create(:ability, company: organization, name: "Escalation Handling") }
  let!(:goal) do
    create(
      :goal,
      :active,
      creator: person_teammate,
      owner: person_teammate,
      title: "Ship Support Playbook",
      privacy_level: "everyone_in_company"
    )
  end

  before { sign_in_as_teammate_for_request(person, organization) }

  describe "Manage links on a document" do
    it "renders manage links and syncs Assignment + Team links" do
      document = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Runbook")

      get manage_links_organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Manage links")
      expect(response.body).to include("clarityLibraryManageLinksPageHelp")
      expect(response.body).to include("Search by name or department")
      expect(response.body).to include("Assignments")
      expect(response.body).to include("Teams")
      expect(response.body).to include("Support Lead")
      expect(response.body).to include("Support Guild")
      expect(response.body).not_to include("Coming soon")
      expect(response.body).to include("Teammates")
      expect(response.body).to include("Abilities")
      expect(response.body).to include("Goals")
      expect(response.body).to include("Only started goals appear here. To link a draft goal, open that goal and use Clarity docs.")
      expect(response.body).to include("Seats")
      expect(response.body).to include("Titles")
      expect(response.body).to include("Values")
      expect(response.body).to include("Departments")
      expect(response.body).to include(person.casual_name)
      expect(response.body).to include(ability.name)
      expect(response.body).to include(goal.title)

      patch manage_links_organization_clarity_document_path(organization, document),
            params: {
              assignment_ids: [assignment.id],
              team_ids: [team.id],
              teammate_ids: [person_teammate.id],
              ability_ids: [ability.id],
              goal_ids: [goal.id]
            }

      expect(response).to redirect_to(manage_links_organization_clarity_document_path(organization, document))
      expect(document.reload.linked_assignments).to include(assignment)
      expect(document.linked_teams).to include(team)
      expect(document.linked_teammates).to include(person_teammate)
      expect(document.linked_abilities).to include(ability)
      expect(document.linked_goals).to include(goal)
    end

    it "lists only active goals for new links, keeps attached inaccessible goals locked, and does not drop them on save" do
      document = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Runbook")
      draft_goal = create(
        :goal,
        :draft,
        creator: person_teammate,
        owner: person_teammate,
        title: "Draft Support Goal",
        privacy_level: "everyone_in_company"
      )
      other_person = create(:person)
      other_teammate = create(:teammate, :unassigned_employee, person: other_person, organization: organization)
      private_linked = create(
        :goal,
        :active,
        :only_creator,
        creator: other_teammate,
        owner: other_teammate,
        title: "Secret Private Goal"
      )
      document.document_links.create!(linkable: private_linked)

      get manage_links_organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include(goal.title)
      expect(response.body).not_to include(draft_goal.title)
      expect(response.body).not_to include(private_linked.title)
      expect(response.body).to include("Inaccessible goal")
      expect(response.body).to include("disabled")
      expect(response.body).to include("Linked and locked")

      patch manage_links_organization_clarity_document_path(organization, document),
            params: { goal_ids: [goal.id] }

      expect(response).to redirect_to(manage_links_organization_clarity_document_path(organization, document))
      expect(document.reload.linked_goals).to contain_exactly(goal, private_linked)
    end

    it "allows unlinking an attached draft the viewer can access, and rejects newly submitting a draft" do
      document = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Runbook")
      attached_draft = create(
        :goal,
        :draft,
        creator: person_teammate,
        owner: person_teammate,
        title: "Attached Draft Goal",
        privacy_level: "everyone_in_company"
      )
      other_draft = create(
        :goal,
        :draft,
        creator: person_teammate,
        owner: person_teammate,
        title: "Other Draft Goal",
        privacy_level: "everyone_in_company"
      )
      document.document_links.create!(linkable: attached_draft)

      get manage_links_organization_clarity_document_path(organization, document)
      expect(response.body).to include(attached_draft.title)
      expect(response.body).not_to include(other_draft.title)

      patch manage_links_organization_clarity_document_path(organization, document),
            params: { goal_ids: [other_draft.id] }

      expect(document.reload.linked_goals).to be_empty
    end
  end

  describe "Assignment chooser + link existing" do
    it "offers create or link existing, then syncs links" do
      document = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Escalation")

      get choose_clarity_document_organization_assignment_path(organization, assignment)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Create a new Document")
      expect(response.body).to include("Link existing Documents")

      get link_clarity_documents_organization_assignment_path(organization, assignment)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Escalation")

      patch link_clarity_documents_organization_assignment_path(organization, assignment),
            params: { document_ids: [document.id] }
      expect(response).to redirect_to(organization_assignment_path(organization, assignment))
      expect(assignment.clarity_documents).to include(document)
    end
  end

  describe "Team chooser + show sections" do
    it "separates owned vs linked docs and can create linked" do
      owned = create(:document, :with_text_block, organization: organization, owner: team, title: "Owned Playbook")
      linked = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Linked How-to")
      linked.document_links.create!(linkable: team)

      get organization_team_path(organization, team)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Clarity docs this team owns")
      expect(response.body).to include("Clarity docs linked to this team")
      expect(response.body).to include("Owned Playbook")
      expect(response.body).to include("Linked How-to")
      expect(response.body.index("Team Members")).to be < response.body.index("Clarity docs linked to this team")
      expect(response.body.index("Clarity docs linked to this team")).to be < response.body.index("Clarity docs this team owns")
      expect(response.body).to include(choose_clarity_document_organization_team_path(organization, team))

      get choose_clarity_document_organization_team_path(organization, team)
      expect(response).to have_http_status(:success)
      expect(response.body).to include(new_organization_clarity_document_path(organization, team_id: team.id))
    end
  end
end
