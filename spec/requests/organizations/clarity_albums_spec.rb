# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::ClarityAlbums", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let!(:teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }
  let(:admin_person) { create(:person) }
  let!(:library_admin) do
    create(:teammate, :unassigned_employee, :clarity_library_admin, person: admin_person, organization: organization)
  end
  let(:other_person) { create(:person) }
  let!(:other_teammate) { create(:teammate, :unassigned_employee, person: other_person, organization: organization) }

  before { sign_in_as_teammate_for_request(person, organization) }

  describe "GET index" do
    it "renders the albums tree with object-lens chrome and page help" do
      album = create(:clarity_album, organization: organization, name: "Onboarding")

      get organization_clarity_albums_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Albums")
      expect(response.body).to include("clarityLibraryAlbumsIndexPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Onboarding")
      expect(response.body).to include("(0)")
      expect(response.body).to include("Add new Album")
      expect(response.body).to include(organization_clarity_album_path(organization, album))
    end

    it "uses the company album label when preferences rename it" do
      create(:company_label_preference, company: organization, label_key: "clarity_album", label_value: "Folder")
      create(:clarity_album, organization: organization, name: "Onboarding")

      get organization_clarity_albums_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Folders")
      expect(response.body).to include("Add new Folder")
    end
  end

  describe "GET show" do
    it "lists viewable docs and a restricted count without hidden titles" do
      album = create(:clarity_album, organization: organization, name: "Sales")
      visible = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Visible Album Doc")
      hidden = create(:document, :with_text_block, :owner_only, organization: organization, owner: other_teammate, title: "Hidden Album Doc")
      album.clarity_album_documents.create!(document: visible)
      album.clarity_album_documents.create!(document: hidden)

      get organization_clarity_album_path(organization, album)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Sales")
      expect(response.body).to include("clarityLibraryAlbumShowPageHelp")
      expect(response.body).to include("Visible Album Doc")
      expect(response.body).not_to include("Hidden Album Doc")
      expect(response.body).to include("1 restricted Clarity document")
      expect(response.body).to include("Loading document")
      expect(response.body).to include("Edit Album")
      expect(response.body).to include("General")
      expect(response.body).to include("col-sm-4")
      expect(response.body).to include("col-sm-8")
      expect(response.body).to include("Documents filed here")
      expect(response.body).to include("Actions")
      expect(response.body).to include("Manage Docs")
      expect(response.body).to include("Add child album")
      expect(response.body).to include("Archive album")
      expect(response.body).to include("View Mode")
      expect(response.body).to include("Quick View")
      expect(response.body).to include("quick-view-rail-col")
      expect(response.body).to include("Select a document to read it here.")
      expect(response.body).not_to include("Save documents")
      expect(response.body.index("General")).to be < response.body.index("Quick View")
      expect(response.body.index("Actions")).to be < response.body.index("Quick View")
      expect(response.body).to include("Created by")
      expect(response.body).to include("Last updated by")
      expect(response.body).to include("View full change history")
      expect(response.body).to include("Who has viewed this")
      expect(response.body).to include("/view_history")
      expect(response.body).to include("item_type=ClarityAlbum")
      expect(response.body).to include("item_id=#{album.id}")
      expect(response.body.index("Actions")).to be < response.body.index("Created by")
      expect(response.body.index("Created by")).to be < response.body.index("Quick View")
    end

    it "scopes Quick View to this album and its child albums" do
      album = create(:clarity_album, organization: organization, name: "Sales")
      child = create(:clarity_album, organization: organization, name: "East", parent_album: album)
      other = create(:clarity_album, organization: organization, name: "Unrelated Album")
      direct = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Direct Sales Doc", body: "Direct body.")
      nested = create(:document, :with_text_block, organization: organization, owner: teammate, title: "East Nested Doc")
      album.clarity_album_documents.create!(document: direct)
      child.clarity_album_documents.create!(document: nested)

      get organization_clarity_album_path(organization, album)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("In this album")
      expect(response.body).to include("Direct Sales Doc")
      expect(response.body).to include("East")
      expect(response.body).to include("(1)")
      expect(response.body).to include("East Nested Doc")
      expect(response.body).not_to include("Unrelated Album")
      expect(response.body).to include(organization_clarity_album_path(organization, child))

      get organization_clarity_album_path(organization, album, doc: direct.id)
      expect(response.body).to include("Direct body.")
      expect(response.body).to include("Open full page")
      expect(response.body).to include("This doc is managed by")
      expect(response.body).to include("teammate #{teammate.person.display_name}")
      expect(response.body).to include(organization_company_teammate_path(organization, teammate))
      expect(response.body).to include("was last published on")
      expect(response.body).to include("open comment")
      expect(response.body).to include("We keep our library clean with your help")
      expect(response.body).to include(organization_clarity_document_path(organization, direct))
    end

    it "shows a disabled Manage Docs button when the teammate cannot publish any document" do
      album = create(:clarity_album, organization: organization, name: "Sales")
      create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Locked Doc")

      get organization_clarity_album_path(organization, album)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Manage Docs")
      expect(response.body).to include("disabled")
      expect(response.body).to include("Only people who can publish a document can file documents in this album.")
      expect(response.body).to include("bi-exclamation-triangle")
    end
  end

  describe "GET/PATCH manage_documents" do
    it "lets a publisher file a document from Manage Docs" do
      album = create(:clarity_album, organization: organization, name: "Sales")
      document = create(:document, :with_text_block, organization: organization, owner: teammate, title: "File Me")
      other_doc = create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Someone Else Doc")

      get manage_documents_organization_clarity_album_path(organization, album)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Manage Docs")
      expect(response.body).to include("clarityLibraryAlbumManageDocumentsPageHelp")
      expect(response.body).to include("File Me")
      expect(response.body).to include("Someone Else Doc")
      expect(response.body).to include("Save documents")

      patch manage_documents_organization_clarity_album_path(organization, album), params: { document_ids: [document.id] }
      expect(response).to redirect_to(organization_clarity_album_path(organization, album))
      follow_redirect!
      expect(response.body).to include("Documents in this album updated.")
      expect(album.reload.documents).to include(document)
      expect(album.documents).not_to include(other_doc)
    end

    it "does not let a non-publisher change another owner's album membership" do
      album = create(:clarity_album, organization: organization, name: "Sales")
      document = create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Locked Doc")
      album.clarity_album_documents.create!(document: document)

      patch manage_documents_organization_clarity_album_path(organization, album), params: { document_ids: [] }
      expect(response).to redirect_to(organization_clarity_album_path(organization, album))
      expect(album.reload.documents).to include(document)
    end
  end

  describe "POST create / PATCH update" do
    it "renders edit with the show/edit mode switcher" do
      album = create(:clarity_album, organization: organization, name: "Editable Album")

      get edit_organization_clarity_album_path(organization, album)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Edit Album")
      expect(response.body).to include("Edit Mode")
      expect(response.body).to include("clarityLibraryAlbumEditPageHelp")
    end

    it "creates a nested album and warns after two levels" do
      root = create(:clarity_album, organization: organization, name: "Root")
      child = create(:clarity_album, organization: organization, name: "Child", parent_album: root)

      get new_organization_clarity_album_path(organization, parent_album_id: child.id)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("nested more than two levels")

      expect {
        post organization_clarity_albums_path(organization), params: {
          clarity_album: { name: "Grandchild", parent_album_id: child.id }
        }
      }.to change(ClarityAlbum, :count).by(1)

      created = ClarityAlbum.order(:id).last
      expect(response).to redirect_to(organization_clarity_album_path(organization, created))
      expect(created.parent_album).to eq(child)
    end

    it "rejects a duplicate active album name under the same parent" do
      create(:clarity_album, organization: organization, name: "HR Docs")

      expect {
        post organization_clarity_albums_path(organization), params: {
          clarity_album: { name: "hr docs" }
        }
      }.not_to change(ClarityAlbum, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("already used under this parent")
    end
  end

  describe "document manage albums" do
    it "lets a publisher file a document and shows the album on the document" do
      album = create(:clarity_album, organization: organization, name: "Playbooks")
      document = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Filed Doc")

      get manage_albums_organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Manage albums")
      expect(response.body).to include("clarityLibraryManageAlbumsPageHelp")
      expect(response.body).to include("Playbooks")

      patch manage_albums_organization_clarity_document_path(organization, document), params: { album_ids: [album.id] }
      expect(response).to redirect_to(manage_albums_organization_clarity_document_path(organization, document))
      expect(document.reload.clarity_albums).to include(album)

      get organization_clarity_document_path(organization, document)
      expect(response.body).to include("Manage albums")
      expect(response.body).to include("Playbooks")
    end
  end

  describe "PATCH archive" do

    it "lets a library admin archive an empty album and blocks archive when docs remain" do
      empty = create(:clarity_album, organization: organization, name: "Empty")
      filled = create(:clarity_album, organization: organization, name: "Filled")
      document = create(:document, organization: organization, owner: teammate)
      filled.clarity_album_documents.create!(document: document)

      sign_in_as_teammate_for_request(admin_person, organization)
      patch archive_organization_clarity_album_path(organization, filled)
      expect(response).to redirect_to(organization_clarity_album_path(organization, filled))
      expect(filled.reload).not_to be_archived

      patch archive_organization_clarity_album_path(organization, empty)
      expect(response).to redirect_to(organization_clarity_albums_path(organization))
      expect(empty.reload).to be_archived
    end
  end
end
