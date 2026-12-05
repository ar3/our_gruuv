# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Clarity Library teammate links", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person, preferred_name: "Alex P.") }
  let!(:teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }
  let(:manager_person) { create(:person) }
  let!(:manager) { create(:teammate, :unassigned_employee, person: manager_person, organization: organization) }
  let(:peer_person) { create(:person) }
  let!(:peer) { create(:teammate, :unassigned_employee, person: peer_person, organization: organization) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil, manager_teammate: manager)
    create(:employment_tenure, teammate: manager, company: organization, started_at: 2.years.ago, ended_at: nil)
    create(:employment_tenure, teammate: peer, company: organization, started_at: 1.year.ago, ended_at: nil)
    teammate.update!(first_employed_at: 1.year.ago)
    manager.update!(first_employed_at: 2.years.ago)
    peer.update!(first_employed_at: 1.year.ago)
  end

  def create_linked_doc(title:, owner: teammate, **attrs)
    document = create(:document, :with_text_block, organization: organization, owner: owner, title: title, **attrs)
    document.document_links.create!(linkable: teammate)
    document
  end

  describe "Teammate Profile lists and chooser" do
    before { sign_in_as_teammate_for_request(person, organization) }

    it "lists owned and linked docs as plain lists and offers the chooser" do
      owned = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Owned Working Notes")
      linked = create_linked_doc(title: "Linked Playbook", owner: manager)
      hidden = create(:document, :with_text_block, :owner_only, organization: organization, owner: manager, title: "Secret Linked")
      hidden.document_links.create!(linkable: teammate)

      get organization_company_teammate_path(organization, teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Docs this person owns")
      expect(response.body).to include("Docs linked to this person")
      expect(response.body).to include("Owned Working Notes")
      expect(response.body).to include("Linked Playbook")
      expect(response.body).not_to include("Secret Linked")
      expect(response.body).to include("restricted Clarity document")
      expect(response.body).to include(choose_clarity_document_organization_company_teammate_path(organization, teammate))
      expect(response.body).to include(organization_clarity_document_path(organization, owned))
      expect(response.body).to include(organization_clarity_document_path(organization, linked))
      expect(response.body.index("Clarity docs")).to be < response.body.index("Organization Permissions")
    end

    it "offers create or link existing, then syncs links" do
      document = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Existing Guide")

      get choose_clarity_document_organization_company_teammate_path(organization, teammate)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Create a new Document")
      expect(response.body).to include("Link existing Documents")
      expect(response.body).to include(new_organization_clarity_document_path(organization, company_teammate_id: teammate.id))

      get link_clarity_documents_organization_company_teammate_path(organization, teammate)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Existing Guide")

      patch link_clarity_documents_organization_company_teammate_path(organization, teammate),
            params: { document_ids: [document.id] }
      expect(response).to redirect_to(organization_company_teammate_path(organization, teammate))
      expect(teammate.clarity_documents).to include(document)
    end

    it "blocks a peer from the Profile chooser" do
      sign_in_as_teammate_for_request(peer_person, organization)

      get choose_clarity_document_organization_company_teammate_path(organization, teammate)
      expect(response).not_to have_http_status(:success)
    end
  end

  describe "linked preview surfaces" do
    it "shows linked preview cards on Internal without a chooser" do
      create_linked_doc(title: "Internal Linked Doc")
      sign_in_as_teammate_for_request(peer_person, organization)

      get internal_organization_company_teammate_path(organization, teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Clarity docs linked to")
      expect(response.body).to include("Internal Linked Doc")
      expect(response.body.index("Employment Information")).to be < response.body.index("Internal Linked Doc")
      expect(response.body.index("Internal Linked Doc")).to be < response.body.index('id="teams"')
      expect(response.body.index('id="teams"')).to be < response.body.index('id="views"')
      expect(response.body.index('id="views"')).to be < response.body.index('id="ogos-received"')
      expect(response.body).to include("Views for")
      expect(response.body).not_to include("add more docs about me")
      expect(response.body).not_to include(choose_clarity_document_organization_company_teammate_path(organization, teammate))
    end

    it "shows a subtle add-more button on Internal when viewing your own page" do
      create_linked_doc(title: "My Linked Doc")
      sign_in_as_teammate_for_request(person, organization)

      get internal_organization_company_teammate_path(organization, teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("My Linked Doc")
      expect(response.body).to include("add more docs about me")
      expect(response.body).to include(choose_clarity_document_organization_company_teammate_path(organization, teammate))
    end

    it "shows linked preview cards on Manager profile" do
      create_linked_doc(title: "Manager Linked Doc")
      create(:assignment_tenure, teammate: teammate, assignment: create(:assignment, company: organization, title: "Support Lead"))
      sign_in_as_teammate_for_request(manager_person, organization)

      get complete_picture_organization_company_teammate_path(organization, teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Clarity docs linked to")
      expect(response.body).to include("Manager Linked Doc")
      expect(response.body.index("Current Position")).to be < response.body.index("Manager Linked Doc")
      expect(response.body.index("Manager Linked Doc")).to be < response.body.index("Active Assignments")
      expect(response.body).not_to include(choose_clarity_document_organization_company_teammate_path(organization, teammate))
      expect(response.body).not_to include("Tell folks about you with an About")
      expect(response.body).not_to include("add more docs about me")
    end

    it "shows a subtle add-more button on Manager profile when viewing your own page with linked docs" do
      create_linked_doc(title: "My Manager Linked Doc")
      sign_in_as_teammate_for_request(person, organization)

      get complete_picture_organization_company_teammate_path(organization, teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("My Manager Linked Doc")
      expect(response.body).to include("add more docs about me")
      expect(response.body).to include(choose_clarity_document_organization_company_teammate_path(organization, teammate))
    end

    it "shows a self-only About doc button on Manager profile when no linked docs are visible" do
      sign_in_as_teammate_for_request(person, organization)

      get complete_picture_organization_company_teammate_path(organization, teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Tell folks about you with an About Alex P. doc")
      expect(response.body).to include(new_organization_clarity_document_path(organization, company_teammate_id: teammate.id))
      expect(response.body.index("Current Position")).to be < response.body.index("Tell folks about you with an About Alex P. doc")
    end

    it "does not show the About doc button to a manager when no linked docs are visible" do
      sign_in_as_teammate_for_request(manager_person, organization)

      get complete_picture_organization_company_teammate_path(organization, teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("No Clarity docs linked yet.")
      expect(response.body).not_to include("Tell folks about you with an About")
    end

    it "shows linked preview cards at the bottom of Whole person" do
      create_linked_doc(title: "Whole Person Linked Doc")
      create(:prompt_template, :available, company: organization)
      sign_in_as_teammate_for_request(manager_person, organization)

      get my_growth_whole_person_organization_company_teammate_path(organization, teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Whole Person Linked Doc")
      expect(response.body.index("Begin with the end")).to be < response.body.index("Whole Person Linked Doc")
      expect(response.body).not_to include("add more docs about me")
      expect(response.body).not_to include(choose_clarity_document_organization_company_teammate_path(organization, teammate))
    end

    it "shows a subtle add-more button on Whole person when viewing your own page" do
      create_linked_doc(title: "My Whole Person Linked Doc")
      create(:prompt_template, :available, company: organization)
      sign_in_as_teammate_for_request(person, organization)

      get my_growth_whole_person_organization_company_teammate_path(organization, teammate)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("My Whole Person Linked Doc")
      expect(response.body).to include("add more docs about me")
      expect(response.body).to include(choose_clarity_document_organization_company_teammate_path(organization, teammate))
    end
  end

  describe "Public Profile" do
    it "shows only public-ACL linked docs and hides org-visible docs" do
      public_doc = create(:document, :with_text_block, :public_everywhere, organization: organization, owner: teammate, title: "Public Working With Me")
      public_doc.document_links.create!(linkable: teammate)
      create_linked_doc(title: "Org Only Linked Doc")

      get public_person_path(person)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Public Clarity docs")
      expect(response.body).to include("Public Working With Me")
      expect(response.body).not_to include("Org Only Linked Doc")
      expect(response.body).not_to include("restricted Clarity document")
    end
  end
end
