# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Clarity Library ability links", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let!(:teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }
  let!(:ability) { create(:ability, company: organization, name: "Escalation Handling", created_by: person, updated_by: person) }

  before { sign_in_as_teammate_for_request(person, organization) }

  def create_linked_doc(title:, owner: teammate, **attrs)
    document = create(:document, :with_text_block, organization: organization, owner: owner, title: title, **attrs)
    document.document_links.create!(linkable: ability)
    document
  end

  describe "Ability show chooser and previews" do
    it "lists visible linked docs, restricted counts, and the chooser" do
      visible = create_linked_doc(title: "Visible Ability Playbook")
      hidden_owner = create(:teammate, :unassigned_employee, organization: organization)
      hidden = create(:document, :with_text_block, :owner_only, organization: organization, owner: hidden_owner, title: "Secret Ability Notes")
      hidden.document_links.create!(linkable: ability)

      get organization_ability_path(organization, ability)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Clarity docs linked to Escalation Handling")
      expect(response.body).to include("Visible Ability Playbook")
      expect(response.body).not_to include("Secret Ability Notes")
      expect(response.body).to include("restricted Clarity document")
      expect(response.body).to include(organization_clarity_document_path(organization, visible))
      expect(response.body).to include(choose_clarity_document_organization_ability_path(organization, ability))
      expect(response.body.index("Clarity docs linked to Escalation Handling")).to be < response.body.index("Public Kudos")
    end

    it "offers create or link existing, then syncs links" do
      document = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Existing Ability Guide")

      get choose_clarity_document_organization_ability_path(organization, ability)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Create a new Document")
      expect(response.body).to include("Link existing Documents")
      expect(response.body).to include(new_organization_clarity_document_path(organization, ability_id: ability.id))

      get link_clarity_documents_organization_ability_path(organization, ability)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Existing Ability Guide")

      patch link_clarity_documents_organization_ability_path(organization, ability),
            params: { document_ids: [document.id] }
      expect(response).to redirect_to(organization_ability_path(organization, ability))
      expect(ability.clarity_documents).to include(document)
    end
  end

  describe "document show" do
    it "lists linked Abilities" do
      document = create_linked_doc(title: "Linked Ability Guide")

      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Linked Abilities")
      expect(response.body).to include("Escalation Handling")
      expect(response.body).to include(organization_ability_path(organization, ability))
    end
  end
end
