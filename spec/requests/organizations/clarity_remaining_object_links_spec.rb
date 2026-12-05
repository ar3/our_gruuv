# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Clarity Library seat, title, value, and department links", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let!(:teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization, can_manage_maap: true) }
  let(:position_major_level) { create(:position_major_level) }
  let!(:title) { create(:title, company: organization, position_major_level: position_major_level, external_title: "Support Lead") }
  let!(:seat) { create(:seat, title: title, seat_needed_by: Date.current) }
  let!(:aspiration) { create(:aspiration, company: organization, name: "Customer First") }
  let!(:department) { create(:department, company: organization, name: "Support") }

  before { sign_in_as_teammate_for_request(person, organization) }

  def create_linked_doc(linkable, title:, owner: teammate, **attrs)
    document = create(:document, :with_text_block, organization: organization, owner: owner, title: title, **attrs)
    document.document_links.create!(linkable: linkable)
    document
  end

  describe "Manage links" do
    it "syncs Seat, Title, Value, and Department links" do
      document = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Shared Notes")

      patch manage_links_organization_clarity_document_path(organization, document),
            params: {
              seat_ids: [seat.id],
              title_ids: [title.id],
              aspiration_ids: [aspiration.id],
              department_ids: [department.id]
            }

      expect(response).to redirect_to(manage_links_organization_clarity_document_path(organization, document))
      expect(document.reload.linked_seats).to include(seat)
      expect(document.linked_titles).to include(title)
      expect(document.linked_aspirations).to include(aspiration)
      expect(document.linked_departments).to include(department)
    end
  end

  describe "choosers" do
    it "offers create or link existing for a Seat and returns to Seat show" do
      document = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Existing Seat Guide")

      get choose_clarity_document_organization_seat_path(organization, seat)
      expect(response).to have_http_status(:success)
      expect(response.body).to include(new_organization_clarity_document_path(organization, seat_id: seat.id))

      patch link_clarity_documents_organization_seat_path(organization, seat),
            params: { document_ids: [document.id] }
      expect(response).to redirect_to(organization_seat_path(organization, seat))
      expect(seat.clarity_documents).to include(document)
    end

    it "keeps the default kind when creating from a Title" do
      get new_organization_clarity_document_path(organization, title_id: title.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Will link to Title")
      expect(response.body).to match(/id="document_kind_how_to"[^>]*checked/)
    end

    it "creates a document from a Value and returns to Value show" do
      expect {
        post organization_clarity_documents_path(organization), params: {
          aspiration_id: aspiration.id,
          document: {
            title: "How we live Customer First",
            kind: "how_to",
            body: "Start with the customer.",
            owner_key: "CompanyTeammate_#{teammate.id}"
          }
        }
      }.to change(Document, :count).by(1)
        .and change(DocumentLink, :count).by(1)

      document = Document.order(:id).last
      expect(response).to redirect_to(organization_aspiration_path(organization, aspiration))
      expect(document.linked_aspirations).to contain_exactly(aspiration)
    end

    it "creates a document from a Department and returns to Department show" do
      expect {
        post organization_clarity_documents_path(organization), params: {
          department_id: department.id,
          document: {
            title: "Support department notes",
            kind: "how_to",
            body: "How Support works.",
            owner_key: "CompanyTeammate_#{teammate.id}"
          }
        }
      }.to change(Document, :count).by(1)

      document = Document.order(:id).last
      expect(response).to redirect_to(organization_department_path(organization, department))
      expect(document.linked_departments).to contain_exactly(department)
    end
  end

  describe "restricted counts" do
    it "hides owner-only docs on Seat show and shows a restricted count" do
      create_linked_doc(seat, title: "Visible Seat Doc")
      hidden_owner = create(:teammate, :unassigned_employee, organization: organization)
      secret = create(:document, :with_text_block, :owner_only, organization: organization, owner: hidden_owner, title: "Secret Seat Doc")
      secret.document_links.create!(linkable: seat)

      get organization_seat_path(organization, seat)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Visible Seat Doc")
      expect(response.body).not_to include("Secret Seat Doc")
      expect(response.body).to include("restricted Clarity document")
    end
  end
end
