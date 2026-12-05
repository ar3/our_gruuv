# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Clarity Library goal links", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let!(:teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }
  let!(:goal) do
    create(
      :goal,
      creator: teammate,
      owner: teammate,
      title: "Ship Support Playbook",
      privacy_level: "everyone_in_company",
      started_at: 1.week.ago
    )
  end

  before { sign_in_as_teammate_for_request(person, organization) }

  def create_linked_doc(title:, owner: teammate, **attrs)
    document = create(:document, :with_text_block, organization: organization, owner: owner, title: title, **attrs)
    document.document_links.create!(linkable: goal)
    document
  end

  describe "Goal show chooser and previews" do
    it "lists visible linked docs, restricted counts, and the chooser after Parent & child" do
      visible = create_linked_doc(title: "Visible Goal Playbook")
      hidden_owner = create(:teammate, :unassigned_employee, organization: organization)
      hidden = create(:document, :with_text_block, :owner_only, organization: organization, owner: hidden_owner, title: "Secret Goal Notes")
      hidden.document_links.create!(linkable: goal)

      get organization_goal_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Clarity docs linked to Ship Support Playbook")
      expect(response.body).to include("Visible Goal Playbook")
      expect(response.body).not_to include("Secret Goal Notes")
      expect(response.body).to include("restricted Clarity document")
      expect(response.body).to include(organization_clarity_document_path(organization, visible))
      expect(response.body).to include(choose_clarity_document_organization_goal_path(organization, goal))
      expect(response.body.index("Parent and Child Relationships")).to be < response.body.index("Clarity docs linked to Ship Support Playbook")
    end

    it "shows an empty Clarity docs state plus the chooser when nothing is linked" do
      get organization_goal_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("No Clarity docs linked yet.")
      expect(response.body).to include("Add Document")
      expect(response.body).to include(choose_clarity_document_organization_goal_path(organization, goal))
    end

    it "offers create or link existing, then syncs links" do
      document = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Existing Goal Guide")

      get choose_clarity_document_organization_goal_path(organization, goal)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Create a new Document")
      expect(response.body).to include("Link existing Documents")
      expect(response.body).to include(new_organization_clarity_document_path(organization, goal_id: goal.id))

      get link_clarity_documents_organization_goal_path(organization, goal)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Existing Goal Guide")

      patch link_clarity_documents_organization_goal_path(organization, goal),
            params: { document_ids: [document.id] }
      expect(response).to redirect_to(organization_goal_path(organization, goal))
      expect(goal.clarity_documents).to include(document)
    end

    it "blocks linking a private goal the viewer cannot open" do
      private_goal = create(:goal, creator: create(:teammate, :unassigned_employee, organization: organization), owner: teammate, title: "Private Plan", privacy_level: "only_creator")

      get choose_clarity_document_organization_goal_path(organization, private_goal)
      expect(response).not_to have_http_status(:success)
    end
  end

  describe "Goal Showcase" do
    it "shows the same Clarity docs component as Goal show, including Add Document" do
      get showcase_organization_goal_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("No Clarity docs linked yet.")
      expect(response.body).to include("Add Document")
      expect(response.body).to include(choose_clarity_document_organization_goal_path(organization, goal))

      create_linked_doc(title: "Showcase Linked Doc")
      get showcase_organization_goal_path(organization, goal)

      expect(response.body).to include("Showcase Linked Doc")
      expect(response.body).to include("Add Document")
      expect(response.body).to include(choose_clarity_document_organization_goal_path(organization, goal))
    end
  end

  describe "document show" do
    it "lists linked Goals" do
      document = create_linked_doc(title: "Linked Goal Guide")

      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Linked Goals")
      expect(response.body).to include("Ship Support Playbook")
      expect(response.body).to include(organization_goal_path(organization, goal))
    end
  end
end
