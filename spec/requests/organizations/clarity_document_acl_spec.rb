# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Clarity Library view ACL", type: :request do
  let(:organization) { create(:organization) }
  let(:owner_person) { create(:person) }
  let!(:owner) { create(:teammate, :unassigned_employee, person: owner_person, organization: organization) }
  let(:viewer_person) { create(:person) }
  let!(:viewer) { create(:teammate, :unassigned_employee, person: viewer_person, organization: organization) }
  let(:admin_person) { create(:person) }
  let!(:library_admin) do
    create(:teammate, :unassigned_employee, :clarity_library_admin, person: admin_person, organization: organization)
  end

  before { PaperTrail.enabled = false }
  after { PaperTrail.enabled = true }

  describe "restricted documents" do
    let!(:document) do
      create(
        :document,
        :with_text_block,
        :owner_only,
        organization: organization,
        owner: owner,
        title: "Secret Escalation Playbook",
        body: "Hidden body text."
      )
    end

    it "lets the owner read the document and shows the owner-only banner" do
      sign_in_as_teammate_for_request(owner_person, organization)
      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Secret Escalation Playbook")
      expect(response.body).to include("Hidden body text.")
      expect(response.body).to include("Owners only")
      expect(response.body).to include("essentially a private draft")
    end

    it "hides restricted docs from the library index for other teammates" do
      sign_in_as_teammate_for_request(viewer_person, organization)
      get organization_clarity_documents_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).not_to include("Secret Escalation Playbook")
    end

    it "keeps restricted Quick View content hidden" do
      sign_in_as_teammate_for_request(viewer_person, organization)
      get organization_clarity_documents_path(organization, doc: document.id)
      expect(response).to have_http_status(:success)
      expect(response.body).not_to include("Secret Escalation Playbook")
      expect(response.body).not_to include("Hidden body text.")

      get quick_view_organization_clarity_document_path(organization, document),
          headers: { "Turbo-Frame" => "clarity_quick_view" }
      expect(response).to have_http_status(:forbidden)
      expect(response.body).not_to include("Secret Escalation Playbook")
      expect(response.body).not_to include("Hidden body text.")
    end

    it "renders a 403 page without title, owner, or body for a teammate without access" do
      sign_in_as_teammate_for_request(viewer_person, organization)
      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("You don’t have access to this document.")
      expect(response.body).to include("clarityLibraryAccessDeniedPageHelp")
      expect(response.body).not_to include("Secret Escalation Playbook")
      expect(response.body).not_to include("Hidden body text.")
      expect(response.body).not_to include(owner_person.display_name)
    end

    it "sends unauthenticated visitors to login, then 403 after login without access" do
      get organization_clarity_document_path(organization, document)
      expect(response).to redirect_to(login_path)

      sign_in_as_teammate_for_request(viewer_person, organization)
      get organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("You don’t have access to this document.")
      expect(response.body).not_to include("Secret Escalation Playbook")
    end

    it "blocks draft editing when the teammate cannot view" do
      sign_in_as_teammate_for_request(viewer_person, organization)
      get edit_organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:forbidden)
      expect(response.body).not_to include("Secret Escalation Playbook")
    end

    it "lets a descendant-department teammate view a parent-department document" do
      parent = create(:department, company: organization, name: "Customer Experience")
      child = create(:department, company: organization, name: "Support", parent_department: parent)
      tenure = create(:employment_tenure, company_teammate: viewer, company: organization)
      tenure.position.title.update!(department: child)

      parent_doc = create(
        :document,
        :with_text_block,
        organization: organization,
        owner: owner,
        title: "CX Playbook",
        body: "Parent department notes."
      )
      parent_doc.assign_viewer_from_key!("Department_#{parent.id}")
      parent_doc.save!

      sign_in_as_teammate_for_request(viewer_person, organization)
      get organization_clarity_document_path(organization, parent_doc)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("CX Playbook")
      expect(response.body).to include("Parent department notes.")
    end

    it "lets a Clarity Library Admin view a restricted org document" do
      sign_in_as_teammate_for_request(admin_person, organization)
      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Secret Escalation Playbook")
    end
  end

  describe "public documents" do
    let!(:document) do
      create(
        :document,
        :with_text_block,
        :public_everywhere,
        organization: organization,
        owner: owner,
        title: "Public Handbook",
        body: "Anyone can read this."
      )
    end

    it "renders an anonymous-capable public layout for signed-out visitors" do
      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Public Handbook")
      expect(response.body).to include("Anyone can read this.")
      expect(response.body).to include("Public MAAP")
      expect(response.body).not_to include("Edit document")
      expect(response.body).not_to include("commentable_type=Block")
      expect(response.body).not_to include("Comments on content that no longer exists")
    end
  end

  describe "Assignment restricted counts" do
    it "lists viewable linked docs and a restricted count without titles" do
      assignment = create(:assignment, company: organization, title: "Support Lead")
      visible = create(
        :document,
        :with_text_block,
        :linked_to_assignment,
        organization: organization,
        owner: owner,
        assignment: assignment,
        title: "Visible Assignment Doc"
      )
      create(
        :document,
        :with_text_block,
        :owner_only,
        :linked_to_assignment,
        organization: organization,
        owner: owner,
        assignment: assignment,
        title: "Hidden Assignment Doc",
        body: "Secret assignment notes"
      )

      sign_in_as_teammate_for_request(viewer_person, organization)
      get organization_assignment_path(organization, assignment)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Visible Assignment Doc")
      expect(response.body).not_to include("Hidden Assignment Doc")
      expect(response.body).not_to include("Secret assignment notes")
      expect(response.body).to include("1 restricted Clarity document")
      expect(response.body).to include(organization_clarity_document_path(organization, visible))
    end
  end
end
